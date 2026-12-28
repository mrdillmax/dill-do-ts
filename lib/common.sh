# shellcheck shell=bash
# Shared helpers for install.sh and the maintenance scripts.
[[ -n ${_DILL_DO_TS_COMMON:-} ]] && return 0
_DILL_DO_TS_COMMON=1

: "${DILL_DO_TS_DIR:?DILL_DO_TS_DIR must be set}"
: "${DRY_RUN:=0}"
: "${ASSUME_YES:=0}"
: "${VERBOSE:=0}"

# The backup/record helpers below read REAL_HOME, BACKUP_DIR and STATE_FILE
# without defaults: callers must set them first (install.sh init_setup is the
# reference).

# shellcheck disable=SC2034 # C_BOLD is read by the diagnostic scripts (section headers, summaries)
if [[ -t 1 ]]; then
    C_RESET=$'\033[0m'
    C_DIM=$'\033[2m'
    C_BOLD=$'\033[1m'
    C_RED=$'\033[31m'
    C_GREEN=$'\033[32m'
    C_YELLOW=$'\033[33m'
    C_BLUE=$'\033[34m'
else
    C_RESET="" C_DIM="" C_BOLD="" C_RED="" C_GREEN="" C_YELLOW="" C_BLUE=""
fi

log() {
    printf '%s\n' "$*"
    if [[ -n ${LOG_FILE:-} ]]; then
        printf '%s %s\n' "$(date '+%H:%M:%S')" "$*" >>"$LOG_FILE"
    fi
}

info()  { log "${C_BLUE}::${C_RESET} $*"; }
ok()    { log "${C_GREEN}ok${C_RESET} $*"; }
warn()  { log "${C_YELLOW}warning:${C_RESET} $*"; }
err()   { log "${C_RED}error:${C_RESET} $*" >&2; }
die()   { err "$*"; exit 1; }

# Quote an argv so a verbose line can be pasted back into a shell.
trace_cmd() {
    local arg out=""
    for arg in "$@"; do
        out+="$(printf '%q ' "$arg")"
    done
    printf '%s' "${out% }"
}

verbose_cmd() {
    (( VERBOSE )) && log "${C_DIM}[cmd]${C_RESET} $(trace_cmd "$@")"
    return 0
}

# Keep a rewritten state file writable by the desktop user after a sudo run.
state_file_permissions() {
    local file="$1" mode="${2:-}"
    [[ -n $mode ]] && chmod "$mode" "$file" 2>/dev/null || true
    if (( EUID == 0 )) && [[ -n ${SUDO_UID:-} && -n ${SUDO_GID:-} ]]; then
        chown "$SUDO_UID:$SUDO_GID" "$file" 2>/dev/null || true
    fi
}

# shellcheck source=lib/snapshot.sh
source "$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/snapshot.sh"

# Run a mutating command, or print it in dry-run mode. Verbose mode prints
# the exact argv before running it.
run() {
    if (( DRY_RUN )); then
        log "${C_DIM}[dry-run]${C_RESET} $(trace_cmd "$@")"
        return 0
    fi
    (( VERBOSE )) && log "${C_DIM}[cmd]${C_RESET} $(trace_cmd "$@")"
    "$@"
}

# yay 13 accepts --pgpfetch but never reads it. During a package build it
# imports the keys declared in validpgpkeys from gpg's default keyserver, and
# some kernel build keys are not served there. Point gpg at servers that have them; the
# import still happens once and later installs reuse the keyring.
# shellcheck disable=SC2034 # read by kernel.sh and packages.sh
AUR_GPG_FLAGS=(--gpgflags "--keyserver hkps://keyserver.ubuntu.com --keyserver hkps://pgp.surf.nl")

real_home() {
    local user="${SUDO_USER:-$USER}"
    getent passwd "$user" | cut -d: -f6
}

# A symlink directory above a target is dangerous: cp, install, rm -rf and
# stow all follow it, so writing or deleting through it would touch files
# outside $REAL_HOME (the repository's own source tree, for example). Back up
# the link itself, remove only the link, and create a real directory in its
# place. One link is enough: everything below the new directory is real.
detach_symlinked_parents() {
    local target="$1"
    local rel rest path="$REAL_HOME" part resolved repo_root home_uid runtime_dir
    local -a parts=()

    [[ $target == "$REAL_HOME"/* ]] || return 0
    rel="${target#"$REAL_HOME"/}"
    [[ $rel == */* ]] || return 0
    rest="${rel%/*}"
    IFS=/ read -r -a parts <<<"$rest"

    repo_root="$(cd -P -- "$DILL_DO_TS_DIR" 2>/dev/null && pwd -P)" || repo_root=""
    home_uid="$(stat -c %u -- "$REAL_HOME" 2>/dev/null || true)"

    for part in "${parts[@]}"; do
        [[ -n $part ]] || continue
        path="$path/$part"
        [[ -L $path ]] || continue

        resolved="$(readlink -f -- "$path" 2>/dev/null || true)"

        # Shared XDG locations are owned by the user and other applications;
        # follow them instead of replacing the link with an empty directory.
        case "$path" in
            "$REAL_HOME/.config"|"$REAL_HOME/.local"|"$REAL_HOME/.local/share"|"$REAL_HOME/.local/bin")
                if [[ -n $repo_root ]] &&
                    [[ $resolved == "$repo_root" || $resolved == "$repo_root"/* ]]; then
                    die "symlinked $path resolves into the repository ($resolved); refusing to write through it"
                fi
                continue
                ;;
        esac

        # profile-sync-daemon swaps a running browser profile for a symlink
        # into its runtime tmpfs; following it updates the live profile, while
        # detaching it leaves psd with a plain directory and corrupts the sync.
        runtime_dir="${XDG_RUNTIME_DIR:-/run/user/$home_uid}"
        if [[ -n $resolved ]] &&
            { [[ -n $home_uid && $resolved == "/run/user/$home_uid/psd/"* ]] ||
                [[ $resolved == "$runtime_dir/psd/"* ]]; }; then
            continue
        fi

        warn "replacing symlinked directory: $path"
        snapshot_record_detached_link "$path"
        run rm -f -- "$path" || die "cannot remove symlinked directory: $path"
        if (( !DRY_RUN )) && [[ -L $path ]]; then
            die "symlinked directory still present: $path"
        fi
        run mkdir -- "$path" || die "cannot create directory: $path"
        break
    done
}

file_digest() {
    sha256sum -- "$1" | cut -d' ' -f1
}

# Latest recorded field for a path: digest (4) or original (5). Old rows
# without a fifth column report "-", so a pre-v2 install stays readable.
_managed_field_for() {
    local want="$1" field="$2" kind path source digest original found=""
    [[ -r $STATE_FILE ]] || return 0
    while IFS=$'\t' read -r kind path source digest original; do
        [[ -n ${path:-} ]] || continue
        [[ $path == "$want" ]] || continue
        if [[ $field == digest ]]; then
            found="${digest:--}"
        else
            found="${original:--}"
        fi
    done <"$STATE_FILE"
    [[ -n $found ]] || return 0
    printf '%s' "$found"
}

# The latest row for a path owns its original pointer.
managed_original_for() {
    _managed_field_for "$1" original
}

# Digest recorded by the latest managed row for a path (empty when none).
managed_digest_for() {
    _managed_field_for "$1" digest
}

record_managed() {
    local kind="$1" path="$2" source="$3" digest="${4:--}" original="${5:-}"
    (( DRY_RUN )) && return 0
    local previous line
    previous="$(managed_original_for "$path")"
    [[ -n $previous ]] && original="$previous"
    [[ -n $original ]] || original="-"
    line="$(printf '%s\t%s\t%s\t%s\t%s' "$kind" "$path" "$source" "$digest" "$original")"
    printf '%s\n' "$line" >>"$STATE_FILE"
    if (( EUID == 0 )) && [[ -n ${SUDO_UID:-} && -n ${SUDO_GID:-} ]]; then
        chown "$SUDO_UID:$SUDO_GID" "$STATE_FILE" 2>/dev/null || true
    fi
    if declare -F snapshot_journal_managed_added >/dev/null 2>&1; then
        snapshot_journal_managed_added "$line" || true
    fi
}

# Symlink a repository file into $HOME, backing up anything it replaces.
link_path() {
    local src="$1" dst="$2"

    detach_symlinked_parents "$dst"

    if [[ -L $dst ]] && [[ "$(readlink -f -- "$dst" 2>/dev/null || true)" == "$(readlink -f -- "$src" 2>/dev/null || true)" ]]; then
        log "already linked: $dst"
        return 0
    fi

    LAST_BACKUP=""
    snapshot_journal_path "$dst" symlink || die "cannot record $dst before linking"

    if (( DRY_RUN )); then
        log "${C_DIM}[dry-run]${C_RESET} symlink $dst -> $src"
        return 0
    fi

    (( VERBOSE )) && log "${C_DIM}[cmd]${C_RESET} $(trace_cmd ln -sfn -- "$src" "$dst")"
    snapshot_make_parents "$dst" || die "cannot create parent directories for $dst"
    ln -sfn "$src" "$dst" || die "cannot create symlink: $dst"
    record_managed "link" "$dst" "$src" - "${LAST_BACKUP:-}"
    ok "linked $dst -> $src"
}

# Copy a file with an explicit mode (used for rendered configs). The optional
# fourth argument records where the content came from when src is a temp file.
copy_file() {
    local src="$1" dst="$2" mode="${3:-0644}" recorded_source="${4:-$1}"

    detach_symlinked_parents "$dst"

    if [[ -f $dst ]] && cmp -s -- "$src" "$dst"; then
        log "up to date: $dst"
        # chmod follows a symlink into a file this repository does not own;
        # leave the link and its target alone when the content already matches.
        if (( !DRY_RUN )) && [[ ! -L $dst ]]; then
            chmod "$mode" "$dst"
        fi
        return 0
    fi

    LAST_BACKUP=""
    snapshot_journal_path "$dst" file || die "cannot record $dst before writing"

    if (( DRY_RUN )); then
        log "${C_DIM}[dry-run]${C_RESET} copy $src -> $dst (mode $mode)"
        return 0
    fi

    (( VERBOSE )) && log "${C_DIM}[cmd]${C_RESET} $(trace_cmd install -m "$mode" -- "$src" "$dst")"
    snapshot_make_parents "$dst" || die "cannot create parent directories for $dst"
    install -m "$mode" -- "$src" "$dst" || die "cannot write $dst"
    record_managed "copy" "$dst" "$recorded_source" "$(file_digest "$src")" "${LAST_BACKUP:-}"
    ok "wrote $dst"
}

# The split-monitor-workspaces plugin variant is a Lua package and needs
# Hyprland >= 0.55.0. install.sh calls this before that module installs.
require_hypr_version() {
    local hypr_version minor
    # Ask the Hyprland binary, not hyprctl: hyprctl needs a running session
    # (HYPRLAND_INSTANCE_SIGNATURE) and dies in a bare TTY, while
    # Hyprland --version-json works anywhere and emits the same JSON.
    hypr_version="$(Hyprland --version-json 2>/dev/null | jq -r '.version // ""' 2>/dev/null || true)"
    if [[ -z $hypr_version ]]; then
        die "split-monitor-workspaces requires Hyprland >= 0.55.0 (Lua config); Hyprland not found"
    fi
    # Compare the minor number: Hyprland versions are 0.Y.Z, with or without
    # a leading label ("0.57.2" or "Hyprland 0.57.2").
    minor="$(grep -oP '\.\K\d+' <<<"$hypr_version" | head -1)"
    if [[ -z $minor ]] || (( minor < 55 )); then
        die "split-monitor-workspaces requires Hyprland >= 0.55.0; found $hypr_version"
    fi
}
