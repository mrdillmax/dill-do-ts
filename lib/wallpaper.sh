# shellcheck shell=bash
# Wallpaper path handling.
#
# The image file is never copied into the repository. The installer only
# records its absolute path in a generated, untracked file under $HOME.
[[ -n ${_DILL_DO_TS_WALLPAPER:-} ]] && return 0
_DILL_DO_TS_WALLPAPER=1

wallpaper_state_file() {
    printf '%s\n' "$REAL_HOME/.config/hypr/wallpaper.path"
}

wallpaper_from_state() {
    local state
    state="$(wallpaper_state_file)"
    [[ -r $state ]] || return 1
    local image
    image="$(<"$state")"
    [[ -n $image ]] || return 1
    printf '%s\n' "$image"
}

# The theme menu records its choice in $XDG_STATE_HOME. That file is written
# last, so it is the truth; wallpaper.path is kept in sync for older readers.
wallpaper_theme_state_file() {
    printf '%s\n' "${XDG_STATE_HOME:-$REAL_HOME/.local/state}/dill-do-ts/theme.conf"
}

wallpaper_current_image() {
    local state image
    state="$(wallpaper_theme_state_file)"
    if [[ -r $state ]]; then
        image="$(sed -n 's/^wallpaper=//p' "$state" | head -n1)"
        if [[ -n $image ]]; then
            printf '%s\n' "$image"
            return 0
        fi
    fi
    wallpaper_from_state
}

# Cache key for a wallpaper card. The label carries the "(current)" marker, so
# including it regenerates the caption when the selection changes.
wallpaper_card_key() {
    printf '%s\n%s\n' "$1" "$2"
}

default_wallpaper_source() {
    printf '%s\n' "$DILL_DO_TS_DIR/assets/wallpapers/example.jpg"
}

# Install the repository wallpaper on a first run. An existing choice wins.
install_default_wallpaper() {
    local src dest state recorded

    src="$(default_wallpaper_source)"
    [[ -f $src ]] || return 1
    dest="$REAL_HOME/.local/share/wallpapers/dill-do-ts/example.jpg"

    # The asset is always available in the picker, even when the user already
    # chose a different wallpaper. Only the state file is conditional.
    if (( DRY_RUN )); then
        log "${C_DIM}[dry-run]${C_RESET} install $src -> $dest"
    else
        copy_file "$src" "$dest" 0644
    fi

    state="$(wallpaper_state_file)"
    if [[ -r $state ]]; then
        recorded="$(<"$state")"
        [[ -n $recorded && -f $recorded ]] && return 0
    fi
    # The generated Hyprland config also records a wallpaper; respect it.
    if declare -F theme_wallpaper_path >/dev/null 2>&1 \
        && theme_wallpaper_path >/dev/null 2>&1; then
        return 0
    fi
    (( DRY_RUN )) && return 0

    if declare -F snapshot_journal_path >/dev/null 2>&1; then
        snapshot_journal_path "$state" file || return 1
    fi
    if declare -F snapshot_make_parents >/dev/null 2>&1; then
        snapshot_make_parents "$state" || return 1
    else
        mkdir -p -- "$(dirname -- "$state")" || return 1
    fi
    printf '%s\n' "$dest" >"$state" || return 1
    ok "default wallpaper: $dest"
}
