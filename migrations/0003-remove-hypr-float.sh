#!/usr/bin/env bash
# remove hypr-float — stop helpers and clean up an old install
set -euo pipefail
: "${DOTFILES_DIR:?DOTFILES_DIR is not set}"
# shellcheck source=/dev/null
source "$DOTFILES_DIR/lib/common.sh"

config_home="${XDG_CONFIG_HOME:-$REAL_HOME/.config}"
state="${STATE_FILE:-${STATE_DIR:?}/managed.tsv}"
module_prefix="$DOTFILES_DIR/modules/hypr-float/"

# Stop the old helper processes before their files disappear. Match the exact
# installed command lines, so a reused PID or an unrelated waybar is safe.
stop_processes() {
    local proc pid cmdline
    for proc in /proc/[0-9]*; do
        [[ -r $proc/cmdline ]] || continue
        cmdline="$(tr '\0' ' ' <"$proc/cmdline" 2>/dev/null || true)"
        [[ -n $cmdline ]] || continue
        if [[ $cmdline == *"$REAL_HOME/.local/bin/hypr-float-titlebar.py"* ||
            $cmdline == *"waybar -c $REAL_HOME/.config/waybar/float.jsonc"* ]]; then
            pid="${proc#/proc/}"
            kill "$pid" 2>/dev/null || true
            log "stopped hypr-float process $pid"
        fi
    done
}

# Remove a link this module installed, restoring the backed-up original when
# the manifest recorded one. A path the user replaced with a regular file is
# left untouched.
clean_path() {
    local path="$1" original="$2" target
    [[ -L $path ]] || return 0
    target="$(readlink -m -- "$path" 2>/dev/null || true)"
    [[ $target == "$module_prefix"* ]] || return 0
    if [[ $original != - && -e $original ]]; then
        rm -f -- "$path"
        mkdir -p -- "$(dirname "$path")"
        cp -a -- "$original" "$path"
        log "restored $path from $original"
    else
        rm -f -- "$path"
        log "removed hypr-float link $path"
    fi
}

stop_processes

declare -A original_for=() candidates=()
if [[ -r $state ]]; then
    while IFS=$'\t' read -r _ path source _ original; do
        [[ -n ${path:-} ]] || continue
        if [[ ${source:-} == "$module_prefix"* ]]; then
            candidates["$path"]=1
            original_for["$path"]="${original:--}"
        fi
    done <"$state"
fi

# Known module paths cover an install without a manifest row; only symlinks
# that resolve into the removed module are touched.
for rel in \
    .config/hypr/hypr-float.lua \
    .config/waybar/float.jsonc \
    .local/bin/hypr-float.sh \
    .local/bin/hypr-float-titlebar.py \
    .local/bin/hypr-float-window.sh; do
    candidates["$REAL_HOME/$rel"]=1
done

for path in "${!candidates[@]}"; do
    clean_path "$path" "${original_for[$path]:--}"
done

# Generated config and runtime state belong to the removed feature; only those
# exact files are deleted, never the surrounding directories or user files.
for file in \
    "$config_home/hypr-float/colors.css" \
    "$STATE_DIR/hypr-float.conf" \
    "$STATE_DIR/hypr-float-titlebar.pid" \
    "$STATE_DIR/hypr-float-titlebar.log" \
    "$STATE_DIR/hypr-float-taskbar.pid" \
    "$STATE_DIR/hypr-float-taskbar.log"; do
    if [[ -e $file || -L $file ]]; then
        rm -f -- "$file"
        log "removed hypr-float generated file $file"
    fi
done
rmdir -- "$config_home/hypr-float" 2>/dev/null || true

# Drop the removed module's rows so uninstall and restore stop tracking them.
if [[ -r $state ]] &&
    awk -F'\t' -v p="$module_prefix" '
        NF >= 3 && index($3, p) == 1 { found = 1 }
        END { exit !found }
    ' "$state"; then
    mode="$(stat -c %a "$state" 2>/dev/null || true)"
    tmp="$(mktemp "$state.XXXXXX")"
    awk -F'\t' -v p="$module_prefix" '
        NF >= 3 && index($3, p) == 1 { next }
        { print }
    ' "$state" >"$tmp"
    backup_path "$state"
    mv -f -- "$tmp" "$state"
    state_file_permissions "$state" "$mode"
fi
