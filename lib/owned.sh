# shellcheck shell=bash
# Repo-owned config folders and their one-time whole-folder adoption.
#
# A full install may move ~/.config/{hypr,waybar,rofi,kitty,matugen} into the
# snapshot as a whole tree, then restore only the explicit user files listed
# below and let the modules regenerate the rest. The ownership marker lives
# outside those folders in $STATE_DIR/owned-folders.tsv:
#   <absolute folder>\t<adopting|owned>\t<backup path>
# The marker is journaled in the snapshot before it changes; an interrupted
# "adopting" row resumes from its backup instead of moving the folder again.
# Partial installs (MODULES_ARG) and already-owned folders never move a
# folder as a whole; they use the normal file-by-file install.
[[ -n ${_DILL_DO_TS_OWNED:-} ]] && return 0
_DILL_DO_TS_OWNED=1

OWNED_FOLDER_NAMES=(hypr waybar rofi kitty matugen)

_OWNED_MARKER_JOURNALED=0
_OWNED_AUTORELOAD_RESTORE=0
_OWNED_AUTORELOAD_TRAP=0
_OWNED_PENDING=()

owned_config_dir() {
    printf '%s/.config' "$REAL_HOME"
}

owned_folder_path() {
    printf '%s/%s' "$(owned_config_dir)" "$1"
}

owned_marker_file() {
    printf '%s/owned-folders.tsv' "${STATE_DIR:-${XDG_STATE_HOME:-$REAL_HOME/.local/state}/dill-do-ts}"
}

# Hardware-gated modules are not owners on hosts that cannot run them; this
# mirrors the gates in lib/modules.sh select_modules.
owned_module_applicable() {
    local name="$1"
    case "$name" in
        lid) [[ ${HOST_NAME:-} == laptop ]] ;;
        battery) compgen -G "/sys/class/power_supply/BAT*" >/dev/null 2>&1 ;;
        *) return 0 ;;
    esac
}

# Modules that ship files under .config/<folder> and apply to this host.
owned_folder_owners() {
    local folder="$1" dir name
    for dir in "$DILL_DO_TS_DIR"/modules/*/; do
        name="${dir%/}"
        name="${name##*/}"
        owned_module_applicable "$name" || continue
        [[ -d $dir/.config/$folder ]] || continue
        [[ -n $(find "$dir/.config/$folder" -mindepth 1 \
            \( -type f -o -type l \) -print -quit 2>/dev/null) ]] || continue
        printf '%s\n' "$name"
    done
}

owned_all_owners_selected() {
    local folder="$1" owner
    while IFS= read -r owner; do
        [[ " ${MODULES[*]:-} " == *" $owner "* ]] || return 1
    done < <(owned_folder_owners "$folder")
    return 0
}

owned_missing_owners() {
    local folder="$1" owner out=""
    while IFS= read -r owner; do
        if [[ " ${MODULES[*]:-} " != *" $owner "* ]]; then
            out="${out:+$out }$owner"
        fi
    done < <(owned_folder_owners "$folder")
    printf '%s' "$out"
}

owned_marker_field() {
    local folder="$1" field="$2" marker key
    marker="$(owned_marker_file)"
    key="$(owned_folder_path "$folder")"
    [[ -r $marker ]] || return 1
    # Before the key fix an older installer could leave duplicate rows for the
    # same folder. The newest row is always last, so let it win.
    awk -F'\t' -v f="$key" -v want="$field" '
        $1 == f {
            if (want == 2) value = $2
            else value = $3
            found = 1
        }
        END {
            if (!found) exit 1
            print value
        }
    ' "$marker"
}

owned_marker_state() {
    owned_marker_field "$1" 2
}

owned_marker_backup() {
    owned_marker_field "$1" 3
}

# Journal the marker file in the snapshot before the first marker write of
# this run. A marker that did not exist before is a created row; an existing
# marker is backed up once and later writes in the same run keep that copy.
owned_marker_begin() {
    local marker
    (( DRY_RUN )) && return 0
    if (( _OWNED_MARKER_JOURNALED )); then
        return 0
    fi
    [[ -n ${BACKUP_DIR:-} ]] || return 0
    marker="$(owned_marker_file)"
    snapshot_record_missing_parents "$marker" || return 1
    snapshot_journal_path "$marker" file || return 1
    _OWNED_MARKER_JOURNALED=1
    return 0
}

owned_marker_set() {
    local folder="$1" state="$2" backup="$3" marker key tmp mode="" dir
    marker="$(owned_marker_file)"
    key="$(owned_folder_path "$folder")"
    if (( DRY_RUN )); then
        return 0
    fi
    owned_marker_begin || return 1
    dir="$(dirname -- "$marker")"
    if [[ -r $marker ]]; then
        mode="$(stat -c %a -- "$marker" 2>/dev/null || true)"
    fi
    snapshot_make_parents "$marker" || return 1
    tmp="$(mktemp "$marker.XXXXXX")" || return 1
    {
        if [[ -r $marker ]]; then
            awk -F'\t' -v f="$key" '$1 != f && NF > 0' "$marker"
        fi
        printf '%s\t%s\t%s\n' "$key" "$state" "$backup"
    } | LC_ALL=C sort -t$'\t' -k1,1 >"$tmp" || {
        rm -f -- "$tmp"
        return 1
    }
    if [[ -n $mode ]]; then
        chmod "$mode" -- "$tmp" 2>/dev/null || true
    else
        chmod 0644 -- "$tmp" 2>/dev/null || true
    fi
    mv -f -- "$tmp" "$marker" || {
        rm -f -- "$tmp"
        return 1
    }
    state_file_permissions "$marker" "$mode"
    return 0
}

# Explicit user files preserved across whole-folder adoption.
owned_copy_back_list() {
    case "$1" in
        hypr)
            printf '%s\n' hyprland-gui.lua hyprmod/projection_preset switch_ws.sh
            ;;
        matugen)
            printf '%s\n' templates/steam.css templates/clockwall.env \
                templates/yazi-theme.toml
            ;;
    esac
}

# State-bearing generated files seeded back before modules run, so writers
# can adopt or reuse the existing choice (dock layout and wallpaper path).
owned_seed_list() {
    case "$1" in
        hypr) printf '%s\n' monitor-profiles.conf wallpaper.path ;;
    esac
}

owned_is_copy_back() {
    local folder="$1" rel="$2" item
    while IFS= read -r item; do
        [[ $rel == "$item" ]] && return 0
    done < <(owned_copy_back_list "$folder")
    return 1
}

owned_is_known_generated() {
    case "$1/$2" in
        hypr/colors.lua|hypr/hyprlock.conf|hypr/hyprtoolkit.conf|\
        hypr/control-center.lua|hypr/monitors.lua|hypr/monitors.conf.sh|\
        hypr/input.lua|hypr/hypridle.conf|hypr/hyprsnow.lua|\
        hypr/hyprsnow.conf|hypr/monitor-profiles.conf|hypr/wallpaper.path)
            return 0
            ;;
        waybar/colors.css|rofi/colors.rasi|kitty/themes/Matugen.conf)
            return 0
            ;;
        matugen/config.toml|matugen/output/telegram.tdesktop-palette)
            return 0
            ;;
    esac
    return 1
}

owned_is_repo_shipped() {
    local folder="$1" rel="$2" dir
    for dir in "$DILL_DO_TS_DIR"/modules/*/; do
        if [[ -e ${dir}.config/$folder/$rel || -e ${dir}.config/$folder/$rel.in ]]; then
            return 0
        fi
    done
    return 1
}

owned_symlink_into_repo() {
    local path="$1" target
    [[ -L $path ]] || return 1
    target="$(readlink -f -- "$path" 2>/dev/null || true)"
    [[ -n $target && $target == "$DILL_DO_TS_DIR"/* ]]
}

# Inventory of existing files/symlinks in one owned folder, classified as
# copy-back, regenerate or backup-only, with the planned backup destination.
owned_inventory() {
    local folder="$1" root payload entry rel category
    root="$(owned_folder_path "$folder")"
    payload="${BACKUP_DIR}/.config/$folder"
    [[ -d $root ]] || return 0
    while IFS= read -r entry; do
        [[ -n $entry ]] || continue
        rel="${entry#"$root"/}"
        if owned_is_copy_back "$folder" "$rel"; then
            category="copy-back"
        elif owned_is_known_generated "$folder" "$rel" ||
            owned_symlink_into_repo "$entry" ||
            owned_is_repo_shipped "$folder" "$rel"; then
            category="regenerate"
        else
            category="backup-only"
        fi
        printf '%s\t%s\t%s\n' "$category" "$rel" "$payload/$rel"
    done < <(find "$root" -mindepth 1 \( -type f -o -type l \) -print |
        LC_ALL=C sort)
}

# Record the existing tree as moved (parent and children) before removing it.
owned_backup_tree() {
    local root="$1" payload rel path type
    backup_path "$root" || return 1
    payload="$LAST_BACKUP"
    [[ -n $payload ]] || return 1
    while IFS= read -r rel; do
        [[ -n $rel ]] || continue
        path="$root/$rel"
        snapshot_row_exists "$BACKUP_DIR" "$path" && continue
        if [[ -L $path ]]; then
            type="symlink"
        elif [[ -d $path ]]; then
            type="dir"
        else
            type="file"
        fi
        snapshot_append_row moved "$path" "$type" "$payload/$rel" || return 1
    done < <(cd "$root" && find . -mindepth 1 -printf '%P\n' |
        LC_ALL=C sort)
    LAST_BACKUP="$payload"
    return 0
}

owned_copy_back_one() {
    local root="$1" backup_root="$2" rel="$3" src dst
    src="$backup_root/$rel"
    dst="$root/$rel"
    [[ -e $src || -L $src ]] || return 0
    mkdir -p -- "$(dirname -- "$dst")" || return 1
    cp -a --no-dereference -- "$src" "$dst" || return 1
}

owned_copy_back_from_backup() {
    local folder="$1" backup_root="$2" root rel
    root="$(owned_folder_path "$folder")"
    [[ -d $backup_root ]] || return 0
    while IFS= read -r rel; do
        [[ -n $rel ]] && { owned_copy_back_one "$root" "$backup_root" "$rel" || return 1; }
    done < <(owned_copy_back_list "$folder")
    while IFS= read -r rel; do
        [[ -n $rel ]] && { owned_copy_back_one "$root" "$backup_root" "$rel" || return 1; }
    done < <(owned_seed_list "$folder")
    return 0
}

owned_restore_missing_copy_back() {
    local folder="$1" backup_root="$2" root rel src dst
    root="$(owned_folder_path "$folder")"
    [[ -d $backup_root ]] || return 0
    {
        owned_copy_back_list "$folder"
        owned_seed_list "$folder"
    } | while IFS= read -r rel; do
        [[ -n $rel ]] || continue
        src="$backup_root/$rel"
        dst="$root/$rel"
        [[ -e $src || -L $src ]] || continue
        [[ -e $dst || -L $dst ]] && continue
        mkdir -p -- "$(dirname -- "$dst")" || exit 1
        cp -a --no-dereference -- "$src" "$dst" || exit 1
    done
}

owned_autoreload_value() {
    local out value
    out="$(hyprctl getoption misc:disable_autoreload 2>/dev/null)" || return 1
    value="$(printf '%s\n' "$out" | sed -n 's/^bool:[[:space:]]*//p' | head -n1)"
    case "$value" in
        true|false) printf '%s\n' "$value" ;;
        *) return 1 ;;
    esac
}

# Disable Hyprland's config autoreload while a whole ~/.config/hypr folder is
# moved. Verified via getoption readback; if the command or readback does not
# confirm the new value, return 1 so the caller falls back to file-by-file.
owned_disable_autoreload() {
    local before after

    if [[ -z ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
        return 0
    fi
    command -v hyprctl >/dev/null 2>&1 || return 1
    before="$(owned_autoreload_value)" || return 1
    [[ $before == true ]] && return 0
    if ! hyprctl eval 'hl.config({ misc = { disable_autoreload = true } })' \
        >/dev/null 2>&1; then
        return 1
    fi
    after="$(owned_autoreload_value)" || return 1
    [[ $after == true ]] || return 1
    _OWNED_AUTORELOAD_RESTORE=1
    if (( ! _OWNED_AUTORELOAD_TRAP )); then
        trap 'owned_restore_autoreload' EXIT
        _OWNED_AUTORELOAD_TRAP=1
    fi
    return 0
}

owned_restore_autoreload() {
    local after
    (( _OWNED_AUTORELOAD_RESTORE )) || return 0
    _OWNED_AUTORELOAD_RESTORE=0
    command -v hyprctl >/dev/null 2>&1 || return 0
    if ! hyprctl eval 'hl.config({ misc = { disable_autoreload = false } })' \
        >/dev/null 2>&1; then
        warn "failed to restore Hyprland autoreload"
        return 0
    fi
    after="$(owned_autoreload_value 2>/dev/null || true)"
    if [[ $after != false ]]; then
        warn "Hyprland autoreload readback after restore was not false"
    fi
    return 0
}

owned_pending_add() {
    local folder="$1" item
    for item in "${_OWNED_PENDING[@]:-}"; do
        [[ $item == "$folder" ]] && return 0
    done
    _OWNED_PENDING+=("$folder")
}

owned_print_dry_inventory() {
    local folder="$1" category rel backup
    while IFS=$'\t' read -r category rel backup; do
        log "${C_DIM}[dry-run]${C_RESET} folder $folder: $category $rel -> $backup"
    done < <(owned_inventory "$folder")
}

owned_adopt_folder() {
    local folder="$1" root marker_state marker_backup payload
    local category rel backup
    local -a inventory=() backup_only=()

    root="$(owned_folder_path "$folder")"
    marker_state="$(owned_marker_state "$folder" 2>/dev/null || true)"
    marker_backup="$(owned_marker_backup "$folder" 2>/dev/null || true)"
    payload="${BACKUP_DIR}/.config/$folder"

    if [[ -n ${MODULES_ARG:-} ]]; then
        if [[ $marker_state == adopting && -d $marker_backup ]]; then
            if (( DRY_RUN )); then
                log "${C_DIM}[dry-run]${C_RESET} folder $folder: would resume copy-back from $marker_backup"
            elif [[ $folder == hypr ]] && (( ! _OWNED_AUTORELOAD_RESTORE )) &&
                ! owned_disable_autoreload; then
                warn "folder not cleaned: $root (partial install, and Hyprland autoreload could not be disabled)"
            else
                owned_restore_missing_copy_back "$folder" "$marker_backup" || return 1
            fi
        fi
        return 0
    fi

    if ! owned_all_owners_selected "$folder"; then
        warn "folder not cleaned: $root (owners not selected: $(owned_missing_owners "$folder"))"
        return 0
    fi

    if [[ $marker_state == owned ]]; then
        info "folder already owned by dill-do-ts; installing file-by-file: $root"
        return 0
    fi

    if [[ $marker_state == adopting ]]; then
        if [[ ! -d $marker_backup ]]; then
            warn "folder not cleaned: $root (interrupted adoption has no backup: $marker_backup)"
            return 0
        fi
        if (( DRY_RUN )); then
            log "${C_DIM}[dry-run]${C_RESET} folder $folder: would resume interrupted adoption from $marker_backup"
            owned_print_dry_inventory "$folder"
            return 0
        fi
        if [[ $folder == hypr ]] && ! owned_disable_autoreload; then
            warn "folder not cleaned: $root (Hyprland autoreload could not be disabled and verified; installing file-by-file)"
            return 0
        fi
        info "resuming interrupted folder adoption: $root (backup: $marker_backup)"
        rm -rf -- "$root" || die "cannot clear folder for adoption: $root"
        owned_copy_back_from_backup "$folder" "$marker_backup" || return 1
        owned_pending_add "$folder"
        return 0
    fi

    if [[ ! -e $root && ! -L $root ]]; then
        if (( DRY_RUN )); then
            log "${C_DIM}[dry-run]${C_RESET} folder $folder: absent, would record owned"
            return 0
        fi
        owned_marker_set "$folder" owned "-" || return 1
        return 0
    fi

    if [[ -L $root || ! -d $root ]]; then
        info "folder $root is a symlink or not a directory; installing file-by-file"
        if [[ -L $root ]] && (( ! DRY_RUN )); then
            owned_marker_set "$folder" owned "-" || return 1
        fi
        return 0
    fi

    mapfile -t inventory < <(owned_inventory "$folder")
    for category in "${inventory[@]}"; do
        IFS=$'\t' read -r category rel backup <<<"$category"
        [[ $category == backup-only ]] && backup_only+=("$rel")
    done

    if (( DRY_RUN )); then
        log "${C_DIM}[dry-run]${C_RESET} folder $folder: would adopt $root -> $payload"
        owned_print_dry_inventory "$folder"
        return 0
    fi

    if ((${#backup_only[@]})); then
        for rel in "${backup_only[@]}"; do
            log "backup-only: $root/$rel -> $payload/$rel"
        done
        if ! tui_confirm "Move $root to backup, including the backup-only files listed above?" no; then
            warn "folder not cleaned: $root (backup-only move declined)"
            return 0
        fi
        if (( ASSUME_YES )); then
            log "ASSUME_YES: moving $root with backup-only files; backup: $payload"
        fi
    fi

    if [[ $folder == hypr ]] && ! owned_disable_autoreload; then
        warn "folder not cleaned: $root (Hyprland autoreload could not be disabled and verified; installing file-by-file)"
        return 0
    fi

    owned_backup_tree "$root" || die "cannot back up folder: $root"
    payload="$LAST_BACKUP"
    owned_marker_set "$folder" adopting "$payload" || return 1
    info "adopting repo-owned folder: $root (backup: $payload)"
    run rm -rf -- "$root" || die "cannot clear folder for adoption: $root"
    owned_copy_back_from_backup "$folder" "$payload" || return 1
    owned_pending_add "$folder"
    return 0
}

owned_folders_prepare() {
    local folder
    _OWNED_PENDING=()
    for folder in "${OWNED_FOLDER_NAMES[@]}"; do
        owned_adopt_folder "$folder" || return 1
    done
    return 0
}

owned_finish_adoption() {
    local folder state backup
    if (( ! DRY_RUN )); then
        for folder in "${_OWNED_PENDING[@]:-}"; do
            [[ -n $folder ]] || continue
            state="$(owned_marker_state "$folder" 2>/dev/null || true)"
            [[ $state == adopting ]] || continue
            backup="$(owned_marker_backup "$folder" 2>/dev/null || true)"
            owned_marker_set "$folder" owned "${backup:--}" || return 1
        done
    fi
    _OWNED_PENDING=()
    owned_restore_autoreload
    return 0
}
