# shellcheck shell=bash
# File override layer (ADR 0011, task 215 spec).
#
# A flat overrides/ directory under the dill-do-ts state directory holds
# whole-file user overrides for repo-owned host files. Every consumer asks
# override_source NAME for the winning path; every writer saves through
# override_write NAME; install publishes through the same resolver. An
# override only exists after an explicit user change; deleting it returns
# the file to following hosts/<host>/NAME.
#
# Surface -> writer -> winner table (packaged with the helper so future
# tools know where their writes belong):
#
#   input.lua             mouse-tune.sh, control-center focus_mouse_persist
#                         -> hosts/<host>/input.lua (override wins)
#   monitors.conf.sh      control-center ws_write_preset, monitor-layout
#                         watchdog -> hosts/<host>/monitors.conf.sh
#   monitor-profiles.conf monitor-profiles.sh set-layout
#                         -> hosts/<host>/monitor-profiles.conf
#                         (shell config only: Hyprland never reads it, so
#                         HyprMod has no overlap)
#   cursor.conf           lib/cursor.sh interactive picker
#                         -> hosts/<host>/cursor.conf
#   hyprland-gui.lua      HyprMod's own file, loaded last for Hyprland
#                         options (ADR 0011); this layer never edits it.
#
# Storage: overrides/<NAME> plus the flat sidecar
# overrides/<NAME>.base-sha256 (sha256 of the hosts base at seed time, or
# "-" when the base did not exist). The sidecar is written before the
# override so a crash never leaves an override without a base hash.
[[ -n ${_DILL_DO_TS_OVERRIDE:-} ]] && return 0
_DILL_DO_TS_OVERRIDE=1

_override_warn() {
    if declare -F warn >/dev/null 2>&1; then
        warn "$*"
    else
        printf 'warning: %s\n' "$*" >&2
    fi
}

_override_log() {
    if declare -F log >/dev/null 2>&1; then
        log "$*"
    else
        printf '%s\n' "$*"
    fi
}

# Local copy on purpose: standalone callers (monitor-profiles.sh) source
# only this file, not lib/common.sh where file_digest lives.
_override_sha() {
    sha256sum -- "$1" | cut -d' ' -f1
}

# State root: computed from XDG_STATE_HOME directly, not from STATE_DIR
# (monitor-profiles.sh uses STATE_DIR for its own subdirectory).
override_state_root() {
    printf '%s/dill-do-ts' "${XDG_STATE_HOME:-${REAL_HOME:-$HOME}/.local/state}"
}

override_dir() {
    printf '%s/overrides' "$(override_state_root)"
}

override_path() {
    printf '%s/%s' "$(override_dir)" "$1"
}

override_hash_path() {
    printf '%s/%s.base-sha256' "$(override_dir)" "$1"
}

# Host profile for the base path: HOST_NAME when set, otherwise
# detect_host_type() (source lib/monitors.sh lazily when it is not loaded).
override_host() {
    if [[ -n ${HOST_NAME:-} ]]; then
        printf '%s' "$HOST_NAME"
        return 0
    fi
    if ! declare -F detect_host_type >/dev/null 2>&1 \
        && [[ -r ${DILL_DO_TS_DIR:-}/lib/monitors.sh ]]; then
        # shellcheck source=/dev/null
        source "$DILL_DO_TS_DIR/lib/monitors.sh"
    fi
    if declare -F detect_host_type >/dev/null 2>&1; then
        detect_host_type
    else
        printf 'desktop\n'
    fi
}

override_base() {
    local name="$1"

    if [[ -z ${DILL_DO_TS_DIR:-} ]]; then
        _override_warn "override: DILL_DO_TS_DIR is not set"
        return 1
    fi
    printf '%s/hosts/%s/%s\n' "$DILL_DO_TS_DIR" "$(override_host)" "$name"
}

# Print the winning source: the override when present, else the hosts base.
override_source() {
    local name="$1" ov base

    ov="$(override_path "$name")"
    if [[ -f $ov ]]; then
        printf '%s\n' "$ov"
        return 0
    fi
    base="$(override_base "$name")" || return 1
    printf '%s\n' "$base"
}

# _override_store NAME HASH TMP_CONTENT
#
# Finish an override write: install the sidecar first (when absent), then
# move the prepared content into place atomically.
_override_store() {
    local name="$1" hash="$2" tmp_content="$3" dir hash_file tmp_hash

    dir="$(override_dir)"
    hash_file="$(override_hash_path "$name")"
    if declare -F snapshot_journal_path >/dev/null 2>&1; then
        if [[ ! -f $hash_file ]]; then
            snapshot_journal_path "$hash_file" file || return 1
        fi
        snapshot_journal_path "$dir/$name" file || return 1
    fi
    if [[ ! -f $hash_file ]]; then
        tmp_hash="$(mktemp "$dir/.$name.hash.XXXXXX")" || return 1
        printf '%s\n' "$hash" >"$tmp_hash"
        if ! mv -f -- "$tmp_hash" "$hash_file"; then
            rm -f -- "$tmp_hash"
            return 1
        fi
    fi
    if ! mv -f -- "$tmp_content" "$dir/$name"; then
        rm -f -- "$tmp_content"
        return 1
    fi
}

# override_write NAME < content
#
# Replace overrides/NAME atomically with stdin. On the first write for NAME
# the base hash is recorded (from the hosts base at that moment, or "-");
# an existing sidecar is preserved. Prints the override path. Empty input
# is refused so a failed producer cannot leave an empty override.
override_write() {
    local name="$1" dir hash_file base hash tmp_content

    if [[ ! $name =~ ^[A-Za-z0-9._-]+$ ]]; then
        _override_warn "override: invalid name: $name"
        return 1
    fi
    dir="$(override_dir)"
    hash_file="$(override_hash_path "$name")"
    base="$(override_base "$name")" || return 1

    if (( ! ${DRY_RUN:-0} )) && declare -F snapshot_record_missing_parents >/dev/null 2>&1; then
        snapshot_record_missing_parents "$dir/$name" || return 1
    fi
    mkdir -p -- "$dir" || return 1
    tmp_content="$(mktemp "$dir/.$name.tmp.XXXXXX")" || return 1
    if ! cat >"$tmp_content"; then
        rm -f -- "$tmp_content"
        _override_warn "override: failed to read input for $name"
        return 1
    fi
    if [[ ! -s $tmp_content ]]; then
        rm -f -- "$tmp_content"
        _override_warn "override: refusing to write an empty override $name"
        return 1
    fi
    chmod 0644 -- "$tmp_content"

    if [[ -f $hash_file ]]; then
        hash="$(cat -- "$hash_file" 2>/dev/null || true)"
    elif [[ -r $base ]]; then
        hash="$(_override_sha "$base")"
    else
        hash="-"
    fi
    if ! _override_store "$name" "$hash" "$tmp_content"; then
        rm -f -- "$tmp_content"
        return 1
    fi
    printf '%s\n' "$dir/$name"
}

# Seed overrides/NAME from SRC. Never overwrites an existing override.
override_seed() {
    local name="$1" src="$2"

    if [[ -f $(override_path "$name") ]]; then
        return 1
    fi
    if [[ ! -r $src ]]; then
        _override_warn "override: cannot seed $name from $src"
        return 1
    fi
    if (( ${DRY_RUN:-0} )); then
        _override_log "[dry-run] seed override $name from $src"
        return 0
    fi
    override_write "$name" <"$src" >/dev/null
}

# override_publish NAME [LIVE]
#
# Atomically replace LIVE (default ~/.config/hypr/NAME) with the winning
# source. The temp file lives beside the target, is chmod'ed before the
# move, and mv -T replaces the destination entry itself: a stow symlink at
# LIVE is replaced, never written through, and a symlink to a directory
# cannot swallow the file.
override_publish() {
    local name="$1" live="${2:-}" src dir tmp

    if [[ -z $live ]]; then
        live="${XDG_CONFIG_HOME:-${REAL_HOME:-$HOME}/.config}/hypr/$name"
    fi
    src="$(override_source "$name")" || return 1
    if [[ ! -r $src ]]; then
        _override_warn "override: no source for $name ($src)"
        return 1
    fi
    if (( ${DRY_RUN:-0} )); then
        _override_log "[dry-run] publish $src -> $live"
        return 0
    fi
    # A regular target that already matches the winning source needs no new
    # journal row or rewrite; symlinks are still replaced below.
    if [[ -f $live && ! -L $live ]] && cmp -s -- "$src" "$live"; then
        return 0
    fi
    if declare -F snapshot_journal_path >/dev/null 2>&1; then
        if declare -F snapshot_make_parents >/dev/null 2>&1; then
            snapshot_make_parents "$live" || return 1
        fi
        snapshot_journal_path "$live" file || return 1
    fi
    dir="$(dirname -- "$live")"
    mkdir -p -- "$dir" || return 1
    tmp="$(mktemp "$dir/.$name.tmp.XXXXXX")" || return 1
    if ! cp -- "$src" "$tmp"; then
        rm -f -- "$tmp"
        return 1
    fi
    chmod 0644 -- "$tmp"
    if ! mv -T -f -- "$tmp" "$live"; then
        rm -f -- "$tmp"
        return 1
    fi
    _override_log "published $live"
}

# True when NAME has an override whose stored base hash no longer matches
# the hosts base (including a base that appeared after "-" or disappeared).
override_base_changed() {
    local name="$1" hash_file base stored current

    hash_file="$(override_hash_path "$name")"
    [[ -f $hash_file && -f $(override_path "$name") ]] || return 1
    stored="$(cat -- "$hash_file" 2>/dev/null || true)"
    base="$(override_base "$name")" || return 1
    if [[ -r $base ]]; then
        current="$(_override_sha "$base")"
    else
        current="-"
    fi
    [[ $stored != "$current" ]]
}

# Known override targets (the surface table above).
override_targets() {
    printf '%s\n' input.lua monitors.conf.sh monitor-profiles.conf cursor.conf
}

# List the winning source per target and warn on upstream drift. Read-only:
# safe in dry-run and creates no state directory.
override_report() {
    local name src base

    while IFS= read -r name; do
        src="$(override_source "$name")" || continue
        if [[ -f $(override_path "$name") ]]; then
            _override_log "override source: $name <- $src"
            if override_base_changed "$name"; then
                base="$(override_base "$name")"
                _override_warn "override $name shadows an upstream change to $base (base hash differs from seed)"
            fi
        else
            _override_log "override source: $name <- $src (repo base)"
        fi
    done < <(override_targets)
}

# override_migrate_host_file NAME
#
# Shared migration rule for an uncommitted hosts/<host>/NAME edit: diff,
# confirm, move the edit into an override, then restore the repo file. An
# existing override always blocks the restore (never overwrite an
# override, never run git checkout when the override exists); untracked
# files are refused. The stored hash is taken from the restored file, not
# from the dirty working copy, so the drift warning does not fire right
# after the migration. Returns nonzero whenever uncommitted changes remain
# un-migrated (refused, no prompt, declined, existing override with dirty
# base, override appeared mid-prompt): writers must skip their own write
# then. Returns 0 when the base is clean or migration succeeded. Callers:
# mouse/workspaces/cursor migration tasks.
override_migrate_host_file() {
    local name="$1" base rel host dir tmp_content hash

    [[ -n ${DILL_DO_TS_DIR:-} ]] || { _override_warn "override: DILL_DO_TS_DIR is not set"; return 1; }
    host="$(override_host)"
    base="$(override_base "$name")" || return 1
    rel="hosts/$host/$name"
    if [[ -f $(override_path "$name") ]]; then
        if git -C "$DILL_DO_TS_DIR" diff --quiet HEAD -- "$rel" 2>/dev/null; then
            return 0
        fi
        _override_warn "override: $name already has an override and $rel still has uncommitted changes; not migrating"
        return 1
    fi
    if ! git -C "$DILL_DO_TS_DIR" ls-files --error-unmatch -- "$rel" >/dev/null 2>&1; then
        _override_warn "override: $rel is not tracked by git; refusing to migrate"
        return 1
    fi
    if git -C "$DILL_DO_TS_DIR" diff --quiet HEAD -- "$rel"; then
        return 0
    fi
    git -C "$DILL_DO_TS_DIR" diff HEAD -- "$rel" || true
    if (( ${DRY_RUN:-0} )); then
        _override_log "[dry-run] would migrate uncommitted changes of $rel to override $name"
        return 0
    fi
    if ! declare -F tui_confirm >/dev/null 2>&1; then
        _override_warn "override: no confirmation prompt available; leaving $rel untouched"
        return 1
    fi
    if ! tui_confirm "Move uncommitted changes of $name into an override and restore the repository file?" no; then
        return 1
    fi
    # Re-check after the prompt: never overwrite an override that appeared.
    if [[ -f $(override_path "$name") ]]; then
        _override_warn "override: $name gained an override while migrating $rel; leaving it untouched"
        return 1
    fi

    dir="$(override_dir)"
    if (( ! ${DRY_RUN:-0} )) && declare -F snapshot_record_missing_parents >/dev/null 2>&1; then
        snapshot_record_missing_parents "$dir/$name" || return 1
    fi
    mkdir -p -- "$dir" || return 1
    tmp_content="$(mktemp "$dir/.$name.tmp.XXXXXX")" || return 1
    if ! cp -- "$base" "$tmp_content"; then
        rm -f -- "$tmp_content"
        return 1
    fi
    chmod 0644 -- "$tmp_content"
    if ! git -C "$DILL_DO_TS_DIR" checkout HEAD -- "$rel"; then
        rm -f -- "$tmp_content"
        return 1
    fi
    hash="$(_override_sha "$base")"
    if ! _override_store "$name" "$hash" "$tmp_content"; then
        rm -f -- "$tmp_content"
        return 1
    fi
    _override_log "migrated uncommitted $rel to override $name and restored the repository file"
}

# override_shadow_check NAME
#
# Warn when HyprMod's hyprland-gui.lua (loaded last, ADR 0011) sets values
# the surface also owns; returns 0 on an overlap, 1 otherwise. Best-effort
# Lua text matching (single-line hl.monitor/hl.workspace_rule with the
# owned output, global input table, cursor env theme). monitor-profiles.conf
# is never checked: Hyprland does not read it. Never edits the foreign
# file. Callers: the surface writers (mouse/monitor-layout/cursor).
override_shadow_check() {
    local name="$1" gui src hit=0 out pat
    local -a own=()

    gui="${XDG_CONFIG_HOME:-${REAL_HOME:-$HOME}/.config}/hypr/hyprland-gui.lua"
    [[ -r $gui ]] || return 1
    case "$name" in
        monitor-profiles.conf)
            return 1
            ;;
        input.lua)
            # HyprMod writes only global input:* keys; hl.device (per-device)
            # is never emitted and must not count as an overlap.
            if grep -Eq '(^|[^A-Za-z0-9_])input[[:space:]]*=[[:space:]]*\{' "$gui"; then
                hit=1
            fi
            ;;
        monitors.conf.sh)
            src="$(override_source "$name")" || src=""
            if [[ -r $src ]]; then
                mapfile -t own < <( (
                    # shellcheck source=/dev/null
                    source "$src" >/dev/null 2>&1
                    if [[ -n ${MON_NAME[*]:-} ]]; then
                        printf '%s\n' "${MON_NAME[@]}"
                    fi
                ) )
            else
                own=()
            fi
            if ((${#own[@]})); then
                for out in "${own[@]}"; do
                    [[ -n $out ]] || continue
                    pat="$(printf '%s' "$out" | sed 's/[][\\.^$*+?(){}|]/\\&/g')"
                    if grep -F 'hl.monitor' "$gui" \
                        | grep -Eq "output[[:space:]]*=[[:space:]]*[\"']${pat}[\"']" \
                        || grep -F 'hl.workspace_rule' "$gui" \
                        | grep -Eq "monitor[[:space:]]*=[[:space:]]*[\"']${pat}[\"']"; then
                        hit=1
                    fi
                done
            elif grep -Eq 'hl\.monitor[[:space:]]*\(|hl\.workspace_rule[[:space:]]*\(' "$gui"; then
                hit=1
            fi
            ;;
        cursor.conf)
            if grep -Eq 'XCURSOR_THEME|HYPRCURSOR_THEME' "$gui"; then
                hit=1
            fi
            ;;
    esac
    if ((hit)); then
        _override_warn "override: hyprland-gui.lua also sets $name values and loads last; this change will be masked"
        return 0
    fi
    return 1
}
