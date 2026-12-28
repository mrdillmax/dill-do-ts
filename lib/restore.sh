# shellcheck shell=bash
# Backup listing and snapshot-chain restore. Never touches services.
#
# Snapshots live in ~/.dill-do-ts-backup (DILL_DO_TS_BACKUP_DIR overrides), one
# directory per run with a manifest.tsv. Choosing date X undoes every run from
# the newest down to X; already-undone runs are skipped. /etc and /usr/local
# rows restore in a separate confirmed sudo process, while home rows stay with
# the desktop user. The current state is journaled into a marked safety
# snapshot before writing. Also hosts the pre-install snapper offer
# (maybe_create_snapshot), which never creates snapper configs.
[[ -n ${_DILL_DO_TS_RESTORE:-} ]] && return 0
_DILL_DO_TS_RESTORE=1

: "${DILL_DO_TS_DIR:?DILL_DO_TS_DIR must be set}"

restore_backup_root() {
    printf '%s\n' "${DILL_DO_TS_BACKUP_DIR:-$REAL_HOME/.dill-do-ts-backup}"
}

restore_dates() {
    local root="$1" dir
    [[ -d $root ]] || return 0
    for dir in "$root"/*/; do
        [[ -r $dir/manifest.tsv ]] || continue
        basename "$dir"
    done | sort -V
}

restore_file_count() {
    local manifest="$1/manifest.tsv"
    [[ -r $manifest ]] || { printf '0'; return 0; }
    awk -F'\t' 'NR > 1 && NF >= 2' "$manifest" | wc -l
}

# Maps a restored path back to the module that owns it.
restore_module_for_target() {
    local target="$1" rel m

    case "$target" in
        /etc/*|/usr/local/*) printf 'system'; return 0 ;;
    esac

    rel="${target#"$REAL_HOME"/}"
    for m in "$DILL_DO_TS_DIR"/modules/*/; do
        m="$(basename "$m")"
        if [[ -e "$DILL_DO_TS_DIR/modules/$m/$rel" ]]; then
            printf '%s' "$m"
            return 0
        fi
    done

    case "$rel" in
        .config/hypr/monitors.lua|.config/hypr/monitors.conf.sh|.config/hypr/control-center.lua)
            printf 'hypr' ;;
        .config/hypr/monitor-profiles.conf) printf 'monitor-profiles' ;;
        .config/hypr/input.lua)             printf 'mouse-sensitivity' ;;
        .config/uwsm/env|.config/uwsm/env-hyprland) printf 'uwsm' ;;
        *) printf 'other' ;;
    esac
}

restore_backup_modules() {
    local backup_dir="$1"
    local manifest="$backup_dir/manifest.tsv"
    local target _ module
    local -A seen=()
    local modules=()

    [[ -r $manifest ]] || return 0

    while IFS=$'\t' read -r _ target _ _; do
        [[ -n $target ]] || continue
        module="$(restore_module_for_target "$target")"
        [[ -n ${seen[$module]:-} ]] && continue
        seen["$module"]=1
        modules+=("$module")
    done < <(snapshot_normalize_manifest "$backup_dir")

    local IFS=,
    printf '%s' "${modules[*]}"
}

restore_list() {
    local root date
    local dates=()

    root="$(restore_backup_root)"
    mapfile -t dates < <(restore_dates "$root")

    if ((${#dates[@]} == 0)); then
        printf 'No backups found in %s\n' "$root"
        return 1
    fi

    printf '%-22s %6s  %s\n' "DATE" "FILES" "MODULES"
    for date in "${dates[@]}"; do
        printf '%-22s %6s  %s\n' \
            "$date" \
            "$(restore_file_count "$root/$date")" \
            "$(restore_backup_modules "$root/$date")"
    done
    return 0
}

restore_pick() {
    local root="$1" date line
    local dates=() labels=()

    mapfile -t dates < <(restore_dates "$root")
    ((${#dates[@]})) || return 1

    for date in "${dates[@]}"; do
        labels+=("$date — $(restore_file_count "$root/$date") files — $(restore_backup_modules "$root/$date")")
    done

    line="$(tui_radio "Choose a backup to restore" "${labels[@]}")" || return 1
    printf '%s\n' "${line%% — *}"
}

restore_show_diff() {
    local target="$1" backup="$2" label="$3"

    if [[ ! -e $target ]]; then
        printf 'new file: %s\n' "$target"
    elif cmp -s -- "$target" "$backup"; then
        printf 'unchanged: %s\n' "$target"
    else
        printf '\n--- %s\n' "$label"
        diff -u --label "$target (current)" --label "$target (backup)" -- "$target" "$backup" || true
    fi
}

restore_prepare_backup() {
    local source_date="$1" rows=0

    if [[ -n ${BACKUP_DIR:-} && -r $BACKUP_DIR/manifest.tsv ]]; then
        rows="$(awk 'END { print NR }' "$BACKUP_DIR/manifest.tsv" 2>/dev/null || printf 0)"
    fi
    if [[ -z ${BACKUP_DIR:-} || -r $BACKUP_DIR/restore-from.txt ]] || (( rows > 1 )); then
        BACKUP_DIR="$(snapshot_unique_dir)"
    fi

    if ((DRY_RUN)); then
        info "[dry-run] would back up the current state to $BACKUP_DIR"
        return 0
    fi

    ensure_backup_dir || return 1
    printf '%s\n' "$source_date" >"$BACKUP_DIR/restore-from.txt" || {
        err "cannot record pre-restore backup: $BACKUP_DIR"
        return 1
    }
    if (( EUID == 0 )) && [[ -n ${SUDO_UID:-} && -n ${SUDO_GID:-} ]]; then
        chown -R "$SUDO_UID:$SUDO_GID" "$BACKUP_DIR" 2>/dev/null || true
    fi
    info "pre-restore backup: $BACKUP_DIR"
    return 0
}

# Snapshot directories to undo for DATE, newest first, skipping pre-restore
# safety snapshots and runs already fully undone.
restore_chain_for() {
    local date="$1" modules_csv="${2:-}" scope="${3:-all}"
    local root d
    local -a all=()
    root="$(restore_backup_root)"
    mapfile -t all < <(restore_dates "$root")
    local i
    for ((i = ${#all[@]} - 1; i >= 0; i--)); do
        d="${all[$i]}"
        [[ "$d" < "$date" ]] && continue
        snapshot_is_pre_state "$root/$d" && continue
        if [[ -z $modules_csv ]] && snapshot_is_undone "$root/$d" "$scope"; then
            continue
        fi
        printf '%s\n' "$d"
    done
}

restore_count_scope() {
    local date="$1" modules_csv="${2:-}" scope="${3:-all}" root d total=0 count op path _type backup
    root="$(restore_backup_root)"
    while IFS= read -r d; do
        count=0
        while IFS=$'\t' read -r op path _type backup; do
            snapshot_row_wanted "$path" "$modules_csv" "$scope" && count=$((count + 1))
        done < <(snapshot_normalize_manifest "$root/$d")
        total=$((total + count))
    done < <(restore_chain_for "$date" "$modules_csv" "$scope")
    printf '%s' "$total"
}

# Undo every snapshot from the newest down to DATE for one scope.
_restore_scope() {
    local date="$1" modules_csv="${2:-}" scope="${3:-all}"
    local root d total=0 count restored=0 op path _type backup label
    local -a chain=()

    root="$(restore_backup_root)"
    mapfile -t chain < <(restore_chain_for "$date" "$modules_csv" "$scope")
    if ((${#chain[@]} == 0)); then
        info "nothing to restore for $date ($scope)"
        return 0
    fi

    for d in "${chain[@]}"; do
        snapshot_validate_dir "$root/$d" "$modules_csv" "$scope" || return 1
        count=0
        while IFS=$'\t' read -r op path _type backup; do
            snapshot_row_wanted "$path" "$modules_csv" "$scope" || continue
            count=$((count + 1))
            if [[ ( $op == moved || $op == detached-link ) && -n $backup && $backup != - && $_type == file ]]; then
                restore_show_diff "$path" "$backup" "$d"
            fi
        done < <(snapshot_normalize_manifest "$root/$d")
        total=$((total + count))
    done

    if (( total == 0 )); then
        info "nothing to restore for the selected filter"
        return 0
    fi

    if (( !DRY_RUN )); then
        if [[ ${RESTORE_CONFIRMED:-0} != 1 ]] &&
            ! tui_confirm "Restore $total path(s) from $date (undoing ${#chain[@]} snapshot(s))?" no; then
            info "restore cancelled"
            return 0
        fi
        restore_prepare_backup "$date" || return 1
    fi

    for d in "${chain[@]}"; do
        count=0
        while IFS=$'\t' read -r op path _type backup; do
            snapshot_row_wanted "$path" "$modules_csv" "$scope" && count=$((count + 1))
        done < <(snapshot_normalize_manifest "$root/$d")
        snapshot_undo_dir "$root/$d" "$modules_csv" "$scope" || return 1
        snapshot_update_managed "$root/$d" "$modules_csv" "$scope" || return 1
        if [[ -z $modules_csv ]] && (( count > 0 )) && (( !DRY_RUN )); then
            snapshot_mark_undone "$root/$d" "$scope"
        fi
        restored=$((restored + count))
    done

    if ((DRY_RUN)); then
        info "[dry-run] would restore $restored path(s) from $date"
    else
        ok "restored $restored path(s) from $date"
        info "pre-restore backup: $BACKUP_DIR"
        info "no service was restarted; run scripts/doctor.sh to verify"
    fi
    return 0
}

# System rows under sudo get a separate confirmed root process that touches
# only /etc and /usr/local rows; home rows stay with the desktop user.
restore_run_system_via_sudo() {
    local date="$1" modules_csv="${2:-}" installer="$DILL_DO_TS_DIR/install.sh"
    local sudo_bin="${SUDO_BIN:-sudo}"

    if (( DRY_RUN )); then
        _restore_scope "$date" "$modules_csv" system
        return $?
    fi
    "$sudo_bin" env RESTORE_CONFIRMED=1 \
        HOST_NAME="${HOST_NAME:-desktop}" GPU_PROFILE="${GPU_PROFILE:-software}" \
        DILL_DO_TS_BACKUP_DIR="${DILL_DO_TS_BACKUP_DIR:-}" \
        bash -c '
            source "$1"
            init_setup
            RESTORE_CONFIRMED=1
            _restore_scope "$2" "$3" system
        ' _ "$installer" "$date" "$modules_csv"
}

# restore_run [date] [module1,module2]
restore_run() {
    local date="${1:-}" modules_csv="${2:-}" root
    local effective_euid="${RESTORE_EUID:-$EUID}"
    local home_rows system_rows rc=0 sys_rc=0

    root="$(restore_backup_root)"

    if [[ -z $date ]]; then
        restore_list || return 1
        date="$(restore_pick "$root")" || { warn "no backup selected"; return 1; }
    fi

    if [[ ! -d $root/$date || ! -r $root/$date/manifest.tsv ]]; then
        err "backup not found or has no manifest: $root/$date"
        return 1
    fi

    home_rows="$(restore_count_scope "$date" "$modules_csv" home)"
    system_rows="$(restore_count_scope "$date" "$modules_csv" system)"

    if (( effective_euid == 0 )); then
        if (( home_rows > 0 )); then
            warn "skipping $home_rows home path(s) under sudo; restore them as your desktop user"
        fi
        if (( system_rows == 0 )); then
            info "nothing to restore for the selected filter"
            return 0
        fi
        _restore_scope "$date" "$modules_csv" system
        return $?
    fi

    if [[ ${RESTORE_HOME_ONLY:-0} != 1 ]]; then
        if (( system_rows > 0 )); then
            if (( DRY_RUN )); then
                _restore_scope "$date" "$modules_csv" system
            elif tui_confirm "Restore $system_rows system path(s) under /etc and /usr/local with sudo? This is a separate confirmation from home files." no; then
                restore_run_system_via_sudo "$date" "$modules_csv" || sys_rc=$?
            else
                warn "system files skipped"
            fi
        fi
    fi

    if (( home_rows > 0 )); then
        _restore_scope "$date" "$modules_csv" home || rc=$?
    fi

    if (( rc == 0 && sys_rc != 0 )); then
        rc=$sys_rc
    fi
    return "$rc"
}

# Offer a snapper snapshot before installing. Never creates snapper configs and
# never restarts services.
maybe_create_snapshot() {
    local configs config

    if ! command -v snapper >/dev/null 2>&1; then
        info "snapper not installed; skipping the pre-install snapshot"
        return 0
    fi

    configs="$(snapper --csvout list-configs 2>/dev/null | tail -n +2 | cut -d, -f1 || true)"
    if [[ -z $configs ]]; then
        info "snapper is installed but has no configurations; skipping the pre-install snapshot"
        return 0
    fi

    config="root"
    if ! grep -qx root <<<"$configs"; then
        config="$(printf '%s\n' "$configs" | head -n1)"
    fi

    if ((DRY_RUN)); then
        info "[dry-run] would offer: snapper -c $config create -d \"dill-do-ts pre-install\""
        return 0
    fi

    if ! tui_confirm "Create a snapper snapshot ($config) before installing?" no; then
        info "snapshot skipped"
        return 0
    fi

    info "creating snapshot: snapper -c $config create -d \"dill-do-ts pre-install\""
    if ((EUID == 0)); then
        snapper -c "$config" create -d "dill-do-ts pre-install" || warn "snapper snapshot failed; continuing"
    else
        sudo snapper -c "$config" create -d "dill-do-ts pre-install" || warn "snapper snapshot failed or was cancelled; continuing"
    fi
}
