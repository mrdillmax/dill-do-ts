# shellcheck shell=bash
# Wallpaper-driven colour generation (matugen).
#
# Inputs: the wallpaper path (~/.config/hypr/wallpaper.path, falling back to
# the image line of colors.lua) and an optional source-colour index in the
# dill-do-ts state file (theme.conf). Missing inputs warn and skip; they never
# abort the install. After a real generation waybar receives SIGUSR2.
[[ -n ${_DILL_DO_TS_THEME:-} ]] && return 0
_DILL_DO_TS_THEME=1

_THEME_JOURNAL_PATHS=()
_THEME_JOURNAL_OWNED=()
_THEME_JOURNAL_PRE=()
_THEME_JOURNAL_BEFORE=()

theme_source_index() {
    local state="${XDG_STATE_HOME:-$REAL_HOME/.local/state}/dill-do-ts/theme.conf" value="auto"

    if [[ -r $state ]]; then
        value="$(sed -n 's/^source_index=//p' "$state" | tail -n1)"
    fi
    [[ $value =~ ^[0-4]$ ]] && printf '%s' "$value"
}

theme_source_args() {
    local index
    if index="$(theme_source_index)" && [[ -n $index ]]; then
        printf '%s\n' --source-color-index "$index"
    else
        printf '%s\n' --prefer saturation
    fi
}

theme_wallpaper_path() {
    local candidate=""

    if [[ -r $REAL_HOME/.config/hypr/wallpaper.path ]]; then
        candidate="$(<"$REAL_HOME/.config/hypr/wallpaper.path")"
    elif [[ -r $REAL_HOME/.config/hypr/colors.lua ]]; then
        candidate="$(awk -F'"' '/^[[:space:]]*image[[:space:]]*=/{print $2; exit}' \
            "$REAL_HOME/.config/hypr/colors.lua" 2>/dev/null || true)"
    fi

    [[ -n $candidate && -f $candidate ]] || return 1
    printf '%s\n' "$candidate"
}

# Type, content or link target, and mode of PATH, for before/after comparison.
theme_path_signature() {
    local path="$1"

    if [[ -L $path ]]; then
        if [[ -f $path ]]; then
            printf 'L\t%s\t%s\tF\t%s\t%s\n' \
                "$(stat -c %a -- "$path")" "$(readlink -- "$path")" \
                "$(stat -L -c %a -- "$path")" \
                "$(sha256sum -- "$path" | cut -d' ' -f1)"
        elif [[ -d $path ]]; then
            printf 'L\t%s\t%s\tD\t%s\n' \
                "$(stat -c %a -- "$path")" "$(readlink -- "$path")" \
                "$(stat -L -c %a -- "$path")"
        else
            printf 'L\t%s\t%s\tdangling\n' \
                "$(stat -c %a -- "$path")" "$(readlink -- "$path")"
        fi
    elif [[ -d $path ]]; then
        printf 'D\t%s\n' "$(stat -c %a -- "$path")"
    elif [[ -e $path ]]; then
        printf 'F\t%s\t%s\n' "$(stat -c %a -- "$path")" \
            "$(sha256sum -- "$path" | cut -d' ' -f1)"
    else
        printf 'absent\n'
    fi
}

# Journal every matugen output (existing content or absent path plus missing
# parent directories) before matugen writes it, so a restore is exact. New
# entries are recorded quietly; theme_finalize_outputs drops those whose file
# matugen left unchanged and reports only real changes.
theme_record_outputs() {
    local config="$1" line path home_tilde='~' pre owned resolved target
    local -a targets=()
    local -A seen=()
    _THEME_JOURNAL_PATHS=()
    _THEME_JOURNAL_OWNED=()
    _THEME_JOURNAL_PRE=()
    _THEME_JOURNAL_BEFORE=()
    (( DRY_RUN )) && return 0
    declare -F snapshot_journal_path >/dev/null 2>&1 || return 0
    while IFS= read -r line; do
        [[ $line =~ ^[[:space:]]*output_path[[:space:]]*=[[:space:]]*[\'\"]([^\'\"]+)[\'\"] ]] || continue
        path="${BASH_REMATCH[1]}"
        case "$path" in
            "$home_tilde"/*) path="$REAL_HOME/${path#"$home_tilde"/}" ;;
            '@HOME@/'*)      path="$REAL_HOME/${path#@HOME@/}" ;;
            '@HOME@')        path="$REAL_HOME" ;;
            /*)              ;;
            *)               continue ;;
        esac
        targets=("$path")
        if [[ -L $path ]]; then
            resolved="$(readlink -f -- "$path" 2>/dev/null || true)"
            # A write through an output symlink changes the target, not the
            # link; journal both so restore recovers the target content too.
            if [[ -n $resolved && $resolved != "$path" && -f $resolved ]]; then
                targets+=("$resolved")
            fi
        fi
        for target in "${targets[@]}"; do
            [[ -n ${seen[$target]:-} ]] && continue
            seen["$target"]=1
            if declare -F snapshot_record_missing_parents >/dev/null 2>&1; then
                snapshot_record_missing_parents "$target" || return 1
            fi
            owned=1
            if [[ -n ${BACKUP_DIR:-} ]] && declare -F snapshot_row_exists >/dev/null 2>&1 &&
                snapshot_row_exists "$BACKUP_DIR" "$target"; then
                owned=0
            fi
            pre="moved"
            if [[ ! -e $target && ! -L $target ]]; then
                pre="created"
            fi
            snapshot_journal_path "$target" file 1 || return 1
            _THEME_JOURNAL_PATHS+=("$target")
            _THEME_JOURNAL_OWNED+=("$owned")
            _THEME_JOURNAL_PRE+=("$pre")
            _THEME_JOURNAL_BEFORE+=("$(theme_path_signature "$target")")
        done
    done <"$config"
    return 0
}

# After matugen ran, forget quiet rows it left unchanged, and report a backup
# only for outputs whose content or mode changed during this matugen run.
theme_finalize_outputs() {
    local i path owned pre before after backup
    (( DRY_RUN )) && return 0
    declare -F snapshot_forget_path >/dev/null 2>&1 || return 0
    ((${#_THEME_JOURNAL_PATHS[@]})) || return 0
    for i in "${!_THEME_JOURNAL_PATHS[@]}"; do
        path="${_THEME_JOURNAL_PATHS[$i]}"
        owned="${_THEME_JOURNAL_OWNED[$i]:-1}"
        pre="${_THEME_JOURNAL_PRE[$i]}"
        before="${_THEME_JOURNAL_BEFORE[$i]}"
        after="$(theme_path_signature "$path")"
        if [[ $before == "$after" ]]; then
            if (( owned )); then
                snapshot_forget_path "$path" || return 1
            fi
            continue
        fi
        if (( !owned )); then
            backup="$(snapshot_backup_for "${BACKUP_DIR:-}" "$path")"
            [[ -n $backup && $backup != - ]] && log "backup: $path -> $backup"
            continue
        fi
        if [[ $pre == moved ]]; then
            backup="$(snapshot_backup_for "${BACKUP_DIR:-}" "$path")"
            [[ -n $backup && $backup != - ]] && log "backup: $path -> $backup"
        fi
    done
    _THEME_JOURNAL_PATHS=()
    _THEME_JOURNAL_OWNED=()
    _THEME_JOURNAL_PRE=()
    _THEME_JOURNAL_BEFORE=()
    return 0
}

# Generate colours during the install step when the pieces exist. Missing
# pieces warn; they do not abort the configuration step.
generate_theme_if_possible() {
    local wallpaper

    if ! command -v matugen >/dev/null 2>&1; then
        warn "matugen is not installed; colours were not generated"
        return 0
    fi
    if [[ ! -r $REAL_HOME/.config/matugen/config.toml ]]; then
        warn "matugen config is missing; colours were not generated"
        return 0
    fi
    if ! wallpaper="$(theme_wallpaper_path)"; then
        warn "no wallpaper recorded; colours were not generated"
        return 0
    fi
    local -a source_args
    local matugen_rc=0
    mapfile -t source_args < <(theme_source_args)

    info "generating colours from $wallpaper"
    if (( !DRY_RUN )); then
        theme_record_outputs "$REAL_HOME/.config/matugen/config.toml" || {
            warn "cannot record matugen outputs; colours were not generated"
            return 1
        }
    fi
    run matugen image "$wallpaper" "${source_args[@]}" --config "$REAL_HOME/.config/matugen/config.toml" ||
        matugen_rc=$?
    if (( !DRY_RUN )); then
        theme_finalize_outputs || warn "could not finalize matugen output backups"
    fi
    if (( !DRY_RUN )) && command -v pkill >/dev/null 2>&1; then
        pkill -SIGUSR2 waybar 2>/dev/null || true
    fi
    return "$matugen_rc"
}
