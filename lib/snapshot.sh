# shellcheck shell=bash
# Snapshot engine shared by install, uninstall and restore.
#
# One run writes one snapshot directory: manifest.tsv records each operation
# before the filesystem changes, one row per path, first record wins:
#   op<TAB>path<TAB>type<TAB>backup
# op is moved (prior state saved), created (path absent before) or
# detached-link (a symlink parent replaced by a real directory); type is
# file, dir or symlink; backup is the payload path or "-".
# Legacy target<TAB>backup manifests are read as moved rows.
[[ -n ${_DILL_DO_TS_SNAPSHOT:-} ]] && return 0
_DILL_DO_TS_SNAPSHOT=1

: "${DILL_DO_TS_DIR:?DILL_DO_TS_DIR must be set}"

snapshot_root() {
    printf '%s\n' "${DILL_DO_TS_BACKUP_DIR:-$REAL_HOME/.dill-do-ts-backup}"
}

# A fresh snapshot directory for one run; a collision inside the same second
# gets a numeric suffix instead of mixing two runs.
snapshot_unique_dir() {
    local root base n=1
    root="$(snapshot_root)"
    base="$root/$(date +%Y-%m-%d_%H%M%S)"
    if [[ ! -e $base ]]; then
        printf '%s\n' "$base"
        return 0
    fi
    while [[ -e $base-$n ]]; do
        n=$((n + 1))
    done
    printf '%s\n' "$base-$n"
}

snapshot_path_type() {
    local path="$1"
    if [[ -L $path ]]; then
        printf 'symlink'
    elif [[ -d $path ]]; then
        printf 'dir'
    else
        printf 'file'
    fi
}

# Snapshot metadata files are not payload.
snapshot_meta_file() {
    case "$(basename -- "$1")" in
        manifest.tsv|restore-from.txt|uninstall-from.txt|undone.txt|\
        undone-home.txt|undone-system.txt|\
        managed-added.tsv|managed-removed.tsv) return 0 ;;
    esac
    return 1
}

ensure_backup_dir() {
    if (( DRY_RUN )); then
        return 0
    fi
    if [[ -d $BACKUP_DIR ]]; then
        [[ -r $BACKUP_DIR/manifest.tsv ]] ||
            printf 'op\tpath\ttype\tbackup\n' >"$BACKUP_DIR/manifest.tsv" ||
            return 1
        return 0
    fi
    if mkdir -p "$BACKUP_DIR" 2>/dev/null &&
        { [[ -r $BACKUP_DIR/manifest.tsv ]] ||
            printf 'op\tpath\ttype\tbackup\n' >"$BACKUP_DIR/manifest.tsv"; }; then
        return 0
    fi
    warn "cannot create backup directory: $BACKUP_DIR"
    return 1
}

# Remove snapshot directories that hold no payload at all. Scans the backup
# root (the parent of the run directory), counting files, symlinks and
# directories so a backup holding only a directory or symlink is never
# deleted.
prune_empty_backups() {
    local root dir_count payload
    (( DRY_RUN )) && return 0
    root="$(snapshot_root)"
    [[ -d $root ]] || return 0
    for dir in "$root"/*/; do
        [[ -d $dir ]] || continue
        [[ -r $dir/manifest.tsv ]] || continue
        payload="$(find "$dir" -mindepth 1 ! -name manifest.tsv ! -name restore-from.txt \
            ! -name uninstall-from.txt ! -name undone.txt \
            ! -name undone-home.txt ! -name undone-system.txt \
            ! -name managed-added.tsv ! -name managed-removed.tsv -print 2>/dev/null | wc -l)"
        dir_count="$payload"
        if (( dir_count == 0 )); then
            # A snapshot that only recorded created paths or managed rows is
            # still real backup data even though it has no payload entries.
            local rows=0
            rows="$(snapshot_normalize_manifest "$dir" | wc -l)"
            if (( rows == 0 )) && [[ ! -s $dir/managed-added.tsv && ! -s $dir/managed-removed.tsv ]]; then
                rm -rf -- "$dir"
                log "removed empty backup: $(basename -- "$dir")"
            fi
        fi
    done
    return 0
}

snapshot_row_exists() {
    local dir="$1" path="$2"
    [[ -r $dir/manifest.tsv ]] || return 1
    awk -F'\t' -v p="$path" '
        NR == 1 { next }
        {
            if ($1 == "moved" || $1 == "created" || $1 == "detached-link") {
                if ($2 == p) found = 1
            } else if ($1 == p) {
                found = 1
            }
        }
        END { exit !found }
    ' "$dir/manifest.tsv"
}

snapshot_backup_for() {
    local dir="$1" path="$2"
    [[ -r $dir/manifest.tsv ]] || return 0
    awk -F'\t' -v p="$path" '
        NR == 1 { next }
        ($1 == "moved" || $1 == "created" || $1 == "detached-link") && $2 == p { out = $4 }
        !($1 == "moved" || $1 == "created" || $1 == "detached-link") && $1 == p { out = $2 }
        END { if (out != "") print out }
    ' "$dir/manifest.tsv"
}

snapshot_append_row() {
    local op="$1" path="$2" type="$3" backup="${4:--}"
    printf '%s\t%s\t%s\t%s\n' "$op" "$path" "$type" "$backup" \
        >>"$BACKUP_DIR/manifest.tsv"
}

snapshot_payload_for() {
    local target="$1" rel
    if [[ $target == "$REAL_HOME"/* ]]; then
        rel="${target#"$REAL_HOME"/}"
    else
        rel="${target#/}"
    fi
    printf '%s/%s\n' "$BACKUP_DIR" "$rel"
}

# Save the current state of PATH into the snapshot before it changes.
# The first record for a path wins, so repeated changes in one run keep the
# state from before the run and never overwrite the original payload.
backup_path() {
    local target="$1" op="${2:-moved}" quiet="${3:-0}"
    local type dest rel

    LAST_BACKUP=""
    if (( DRY_RUN )); then
        log "${C_DIM}[dry-run]${C_RESET} backup $target"
        return 0
    fi
    if ! ensure_backup_dir; then
        die "cannot back up $target; aborting without changing it"
    fi
    if snapshot_row_exists "$BACKUP_DIR" "$target"; then
        LAST_BACKUP="$(snapshot_backup_for "$BACKUP_DIR" "$target")"
        return 0
    fi

    type="$(snapshot_path_type "$target")"
    dest="$(snapshot_payload_for "$target")"
    rel="${dest#"$BACKUP_DIR"/}"

    (( VERBOSE )) && log "${C_DIM}[cmd]${C_RESET} $(trace_cmd cp -a --no-dereference -- "$target" "$dest")"
    if ! mkdir -p -- "$(dirname -- "$dest")" ||
        ! cp -a --no-dereference -- "$target" "$dest" ||
        ! snapshot_append_row "$op" "$target" "$type" "$dest"; then
        LAST_BACKUP=""
        die "backup failed for $target; aborting without changing it"
    fi
    LAST_BACKUP="$dest"
    (( quiet )) || log "backup: $target -> $dest"
    return 0
}

# Drop a row recorded earlier in this snapshot and its payload. Used only for
# entries this run created quietly for a tool that then left the path unchanged;
# an earlier row for the same path is never forgotten by callers.
snapshot_forget_path() {
    local path="$1" payload dir tmp

    (( DRY_RUN )) && return 0
    [[ -n ${BACKUP_DIR:-} && -r $BACKUP_DIR/manifest.tsv ]] || return 0
    payload="$(snapshot_backup_for "$BACKUP_DIR" "$path")"
    tmp="$(mktemp)" || return 1
    if ! awk -F'\t' -v p="$path" '
        NR == 1 { print; next }
        ($1 == "moved" || $1 == "created" || $1 == "detached-link") && $2 == p { next }
        $1 == p { next }
        { print }
    ' "$BACKUP_DIR/manifest.tsv" >"$tmp"; then
        rm -f -- "$tmp"
        return 1
    fi
    mv -- "$tmp" "$BACKUP_DIR/manifest.tsv" || {
        rm -f -- "$tmp"
        return 1
    }
    if [[ -n $payload && $payload == "$BACKUP_DIR"/* && ( -e $payload || -L $payload ) ]]; then
        rm -rf -- "$payload" || return 1
        dir="$(dirname -- "$payload")"
        while [[ $dir == "$BACKUP_DIR"/* ]]; do
            rmdir -- "$dir" 2>/dev/null || break
            dir="$(dirname -- "$dir")"
        done
    fi
    return 0
}

# Record a path that did not exist before this run. The row is written before
# the caller creates the path; a missing path at restore time means the
# interrupted change never happened and is skipped.
snapshot_record_created() {
    local path="$1" type="${2:-file}"
    (( DRY_RUN )) && return 0
    [[ -n ${BACKUP_DIR:-} ]] || return 0
    ensure_backup_dir || die "cannot create backup directory: $BACKUP_DIR"
    if snapshot_row_exists "$BACKUP_DIR" "$path"; then
        return 0
    fi
    snapshot_append_row created "$path" "$type" - ||
        die "cannot record created path: $path"
}

# Journal every path a copy of directory SRC will create at DST, before the
# copy runs. Restore removes those paths individually so a created directory
# that the installer filled is removed rather than kept as non-empty.
snapshot_record_created_tree() {
    local src="$1" dst="$2" rel type
    snapshot_record_created "$dst" dir || return 1
    while IFS= read -r rel; do
        [[ -n $rel ]] || continue
        if [[ -L $src/$rel ]]; then
            type="symlink"
        elif [[ -d $src/$rel ]]; then
            type="dir"
        else
            type="file"
        fi
        snapshot_record_created "$dst/$rel" "$type" || return 1
    done < <(cd "$src" && find . -mindepth 1 -printf '%P\n' | LC_ALL=C sort)
    return 0
}

# Journal a whole-tree replacement before DST is replaced by SRC. Paths that
# already exist under DST keep their prior state in DST's moved payload
# (children point at their copy there); paths only in SRC are created rows.
# Nothing is reported created unless it was absent before the run, so restore
# can remove the replacement children and then put the original tree back.
snapshot_journal_tree_replace() {
    local src="$1" dst="$2" payload rel path type
    local -A old=()

    if [[ ! -e $dst && ! -L $dst ]]; then
        snapshot_record_created_tree "$src" "$dst"
        return
    fi
    backup_path "$dst" || return 1
    (( DRY_RUN )) && return 0
    payload="$LAST_BACKUP"
    [[ -n $payload ]] || return 1

    if [[ -d $dst && ! -L $dst ]]; then
        while IFS= read -r rel; do
            [[ -n $rel ]] || continue
            old["$rel"]=1
            path="$dst/$rel"
            snapshot_row_exists "$BACKUP_DIR" "$path" && continue
            if [[ -L $dst/$rel ]]; then
                type="symlink"
            elif [[ -d $dst/$rel ]]; then
                type="dir"
            else
                type="file"
            fi
            snapshot_append_row moved "$path" "$type" "$payload/$rel" || return 1
        done < <(cd "$dst" && find . -mindepth 1 -printf '%P\n' | LC_ALL=C sort)
    fi

    while IFS= read -r rel; do
        [[ -n $rel ]] || continue
        [[ -n ${old[$rel]:-} ]] && continue
        path="$dst/$rel"
        snapshot_row_exists "$BACKUP_DIR" "$path" && continue
        if [[ -L $src/$rel ]]; then
            type="symlink"
        elif [[ -d $src/$rel ]]; then
            type="dir"
        else
            type="file"
        fi
        snapshot_record_created "$path" "$type" || return 1
    done < <(cd "$src" && find . -mindepth 1 -printf '%P\n' | LC_ALL=C sort)
    return 0
}

# A symlink directory above a target was replaced by a real directory.
snapshot_record_detached_link() {
    local path="$1" dest

    (( DRY_RUN )) && return 0
    ensure_backup_dir || die "cannot create backup directory: $BACKUP_DIR"
    if snapshot_row_exists "$BACKUP_DIR" "$path"; then
        LAST_BACKUP="$(snapshot_backup_for "$BACKUP_DIR" "$path")"
        return 0
    fi
    dest="$(snapshot_payload_for "$path")"
    if ! mkdir -p -- "$(dirname -- "$dest")" ||
        ! cp -a --no-dereference -- "$path" "$dest" ||
        ! snapshot_append_row detached-link "$path" symlink "$dest"; then
        LAST_BACKUP=""
        die "backup failed for symlinked directory $path; aborting without changing it"
    fi
    LAST_BACKUP="$dest"
    return 0
}

# Journal the current state of a path before any mutation: moved when it
# exists (including dangling symlinks), created when it is absent.
snapshot_journal_path() {
    local path="$1" type="${2:-file}" quiet="${3:-0}"
    # shellcheck disable=SC2034 # callers read LAST_BACKUP after this call
    LAST_BACKUP=""
    (( DRY_RUN )) && return 0
    [[ -n ${BACKUP_DIR:-} ]] || return 0
    if [[ -e $path || -L $path ]]; then
        backup_path "$path" moved "$quiet" || return 1
    else
        snapshot_record_created "$path" "$type" || return 1
    fi
}

# Record missing parent directories, parent first, without creating them.
# Used before an external tool (matugen) creates its output tree.
snapshot_record_missing_parents() {
    local path="$1" cur dir
    local -a missing=()
    dir="$(dirname -- "$path")"
    cur="$dir"
    while [[ $cur != / && $cur != . && ! -e $cur && ! -L $cur ]]; do
        missing+=("$cur")
        cur="$(dirname -- "$cur")"
    done
    local i
    for ((i = ${#missing[@]} - 1; i >= 0; i--)); do
        snapshot_record_created "${missing[$i]}" dir || return 1
    done
    return 0
}

# Create missing parent directories, journaling each one before mkdir.
snapshot_make_parents() {
    local path="$1" cur i
    local -a missing=()
    cur="$(dirname -- "$path")"
    while [[ $cur != / && $cur != . && ! -e $cur && ! -L $cur ]]; do
        missing+=("$cur")
        cur="$(dirname -- "$cur")"
    done
    for ((i = ${#missing[@]} - 1; i >= 0; i--)); do
        cur="${missing[$i]}"
        if (( DRY_RUN )); then
            log "${C_DIM}[dry-run]${C_RESET} mkdir $cur"
            continue
        fi
        snapshot_record_created "$cur" dir || return 1
        mkdir -- "$cur" || {
            err "cannot create directory: $cur"
            return 1
        }
    done
    return 0
}

# Journal MANAGED_LINE into the current snapshot so undo can remove it.
snapshot_journal_managed_added() {
    local line="$1"
    (( DRY_RUN )) && return 0
    [[ -n ${BACKUP_DIR:-} ]] || return 0
    ensure_backup_dir || return 1
    printf '%s\n' "$line" >>"$BACKUP_DIR/managed-added.tsv"
}

snapshot_journal_managed_removed() {
    local line="$1"
    (( DRY_RUN )) && return 0
    [[ -n ${BACKUP_DIR:-} ]] || return 0
    ensure_backup_dir || return 1
    printf '%s\n' "$line" >>"$BACKUP_DIR/managed-removed.tsv"
}

snapshot_identical() {
    local path="$1" backup="$2"
    [[ -e $backup || -L $backup ]] || return 1
    if [[ -L $backup ]]; then
        [[ -L $path && "$(readlink -- "$path")" == "$(readlink -- "$backup")" ]] || return 1
    elif [[ -d $backup ]]; then
        [[ -d $path && ! -L $path ]] || return 1
        diff -qr --no-dereference -- "$path" "$backup" >/dev/null 2>&1 || return 1
    else
        [[ -f $path && ! -L $path ]] || return 1
        cmp -s -- "$path" "$backup" || return 1
    fi
    [[ $(stat -c %a -- "$path") == "$(stat -c %a -- "$backup")" ]]
}

snapshot_normalize_manifest() {
    local dir="$1"
    local manifest="$dir/manifest.tsv"
    local f1 f2 f3 f4 seen=0 type
    local -A seen_path=()
    [[ -r $manifest ]] || return 0
    while IFS=$'\t' read -r f1 f2 f3 f4 || [[ -n ${f1:-} ]]; do
        [[ -n ${f1:-} ]] || continue
        if (( !seen )); then
            seen=1
            [[ $f1 == op || $f1 == target ]] && continue
        fi
        case "$f1" in
            moved|created|detached-link)
                [[ -n ${seen_path[$f2]:-} ]] && continue
                seen_path["$f2"]=1
                printf '%s\t%s\t%s\t%s\n' "$f1" "$f2" "${f3:--}" "${f4:--}"
                ;;
            target) continue ;;
            *)
                f2="${f2:-}"
                [[ -n $f2 && -z ${seen_path[$f1]:-} ]] || continue
                seen_path["$f1"]=1
                if [[ -L $f2 ]]; then
                    type=symlink
                elif [[ -d $f2 ]]; then
                    type=dir
                else
                    type="file"
                fi
                printf 'moved\t%s\t%s\t%s\n' "$f1" "$type" "$f2"
                ;;
        esac
    done <"$manifest"
}

snapshot_row_wanted() {
    local path="$1" modules_csv="$2" scope="${3:-all}" module filter
    local -a filters=()
    if [[ $scope == system ]]; then
        case "$path" in
            /etc/*|/usr/local/*) ;;
            *) return 1 ;;
        esac
    elif [[ $scope == home ]]; then
        case "$path" in
            /etc/*|/usr/local/*) return 1 ;;
        esac
    fi
    # The ownership marker sits outside the owned folders and describes them
    # all; revert it whenever a home restore runs, regardless of module filter.
    if [[ $scope != system && $path == */dill-do-ts/owned-folders.tsv ]]; then
        return 0
    fi
    [[ -n $modules_csv ]] || return 0
    IFS=, read -r -a filters <<<"$modules_csv"
    module="$(restore_module_for_target "$path")"
    for filter in "${filters[@]}"; do
        [[ $filter == all || $filter == "$module" ]] && return 0
    done
    return 1
}

# Verify every payload needed by the selected rows before touching anything.
snapshot_validate_dir() {
    local dir="$1" modules_csv="$2" scope="${3:-all}"
    local op path type backup
    while IFS=$'\t' read -r op path type backup; do
        snapshot_row_wanted "$path" "$modules_csv" "$scope" || continue
        [[ $op == moved || $op == detached-link ]] || continue
        if [[ -z $backup || $backup == - || ( ! -e $backup && ! -L $backup ) ]]; then
            warn "backup payload is missing: ${backup:-$path}"
            return 1
        fi
        case "$type" in
            symlink) [[ -L $backup ]] || { warn "backup payload is not a symlink: $backup"; return 1; } ;;
            dir)     [[ -d $backup && ! -L $backup ]] || { warn "backup payload is not a directory: $backup"; return 1; } ;;
            file)    [[ -f $backup && ! -L $backup ]] || { warn "backup payload is not a file: $backup"; return 1; } ;;
        esac
    done < <(snapshot_normalize_manifest "$dir")
    return 0
}

# Journal the pre-restore state into the safety snapshot (first record wins).
snapshot_safety_current() {
    local path="$1" type="${2:-file}"
    (( DRY_RUN )) && return 0
    [[ -n ${BACKUP_DIR:-} ]] || return 0
    if snapshot_row_exists "$BACKUP_DIR" "$path"; then
        return 0
    fi
    if [[ -e $path || -L $path ]]; then
        backup_path "$path" || return 1
    else
        snapshot_record_created "$path" "$type" || return 1
    fi
}

# Undo one snapshot. Phase A removes current replacements children-first; Phase
# B restores originals parents-first. Every rm/rmdir/mkdir/cp is checked.
snapshot_undo_dir() {
    local dir="$1" modules_csv="${2:-}" scope="${3:-all}"
    local op path type backup depth slashes i idx line
    local -a ops=() paths=() types=() backups=() depths=()
    declare -A already=() blocked=()

    while IFS=$'\t' read -r op path type backup; do
        snapshot_row_wanted "$path" "$modules_csv" "$scope" || continue
        slashes="${path//[^\/]/}"
        depth=${#slashes}
        idx=${#paths[@]}
        ops[idx]="$op"
        paths[idx]="$path"
        types[idx]="$type"
        backups[idx]="$backup"
        depths[idx]="$depth"
    done < <(snapshot_normalize_manifest "$dir")

    ((${#paths[@]})) || return 0

    local -a order=()
    mapfile -t order < <(
        for i in "${!paths[@]}"; do
            printf '%s\t%s\n' "${depths[$i]}" "$i"
        done | sort -t$'\t' -k1,1nr -k2,2nr | cut -f2
    )

    # Phase A: remove what the run created/replaced, children before parents.
    for line in "${order[@]}"; do
        i="$line"
        op="${ops[$i]}" path="${paths[$i]}" type="${types[$i]}" backup="${backups[$i]}"
        if (( DRY_RUN )); then
            case "$op" in
                created) [[ -e $path || -L $path ]] && log "${C_DIM}[dry-run]${C_RESET} remove $path" ;;
                moved|detached-link) [[ -e $path || -L $path ]] && log "${C_DIM}[dry-run]${C_RESET} remove $path before restore" ;;
            esac
            continue
        fi
        case "$op" in
            created)
                [[ -e $path || -L $path ]] || continue
                if [[ $type == dir ]]; then
                    if [[ -L $path || ! -d $path ]]; then
                        warn "keeping $path: expected a created directory"
                        continue
                    fi
                    if [[ -n "$(ls -A -- "$path" 2>/dev/null)" ]]; then
                        warn "keeping non-empty created directory: $path"
                        continue
                    fi
                    snapshot_safety_current "$path" dir || return 1
                    if ! rmdir -- "$path" 2>/dev/null; then
                        warn "keeping created directory: $path"
                    fi
                else
                    if [[ -d $path && ! -L $path ]]; then
                        warn "keeping $path: expected a created $type, found a directory"
                        continue
                    fi
                    snapshot_safety_current "$path" "$type" || return 1
                    rm -f -- "$path" || {
                        err "cannot remove created path: $path"
                        return 1
                    }
                fi
                ;;
            moved)
                [[ -e $path || -L $path ]] || continue
                if snapshot_identical "$path" "$backup"; then
                    already["$path"]=1
                    continue
                fi
                if [[ -d $path && ! -L $path ]]; then
                    if [[ -n "$(ls -A -- "$path" 2>/dev/null)" ]]; then
                        # Children are restored from their own rows; keep the
                        # directory contents but put the original mode back.
                        if [[ $type == dir && -d $backup && ! -L $backup ]]; then
                            chmod --reference="$backup" -- "$path" 2>/dev/null || true
                        fi
                        warn "keeping non-empty directory: $path"
                        blocked["$path"]=1
                        continue
                    fi
                    snapshot_safety_current "$path" dir || return 1
                    if ! rmdir -- "$path" 2>/dev/null; then
                        warn "keeping directory: $path"
                        blocked["$path"]=1
                    fi
                else
                    snapshot_safety_current "$path" "$type" || return 1
                    rm -f -- "$path" || {
                        err "cannot remove replaced path: $path"
                        return 1
                    }
                fi
                ;;
            detached-link)
                [[ -e $path || -L $path ]] || continue
                if snapshot_identical "$path" "$backup"; then
                    already["$path"]=1
                    continue
                fi
                if [[ -d $path && ! -L $path ]]; then
                    if [[ -n "$(ls -A -- "$path" 2>/dev/null)" ]]; then
                        warn "keeping non-empty directory: $path"
                        blocked["$path"]=1
                        continue
                    fi
                    snapshot_safety_current "$path" dir || return 1
                    if ! rmdir -- "$path" 2>/dev/null; then
                        warn "keeping directory: $path"
                        blocked["$path"]=1
                    fi
                else
                    snapshot_safety_current "$path" symlink || return 1
                    rm -f -- "$path" || {
                        err "cannot remove replaced symlink: $path"
                        return 1
                    }
                fi
                ;;
        esac
    done

    # Phase B: put originals back parents before children, never nesting.
    mapfile -t order < <(
        for i in "${!paths[@]}"; do
            printf '%s\t%s\n' "${depths[$i]}" "$i"
        done | sort -t$'\t' -k1,1n -k2,2n | cut -f2
    )
    for line in "${order[@]}"; do
        i="$line"
        op="${ops[$i]}" path="${paths[$i]}" type="${types[$i]}" backup="${backups[$i]}"
        [[ $op == moved || $op == detached-link ]] || continue
        [[ -n ${already[$path]:-} || -n ${blocked[$path]:-} ]] && continue
        [[ -n $backup && $backup != - ]] || continue
        if (( DRY_RUN )); then
            log "${C_DIM}[dry-run]${C_RESET} restore $path <- $backup"
            continue
        fi
        if [[ -e $path || -L $path ]]; then
            if snapshot_identical "$path" "$backup"; then
                continue
            fi
            warn "keeping existing $path: not overwriting it with the backup"
            continue
        fi
        snapshot_safety_current "$path" "$type" || return 1
        snapshot_make_parents "$path" || return 1
        (( VERBOSE )) && log "${C_DIM}[cmd]${C_RESET} $(trace_cmd cp -a --no-dereference -- "$backup" "$path")"
        cp -a --no-dereference -- "$backup" "$path" || {
            err "cannot restore $path from $backup"
            return 1
        }
        log "restored $path"
    done
    return 0
}

snapshot_has_managed_markers() {
    local dir="$1"
    [[ -r $dir/managed-added.tsv || -r $dir/managed-removed.tsv ]]
}

# Apply a snapshot's managed.tsv journal to the state file.
snapshot_update_managed() {
    local dir="$1" modules_csv="${2:-}" scope="${3:-all}"
    local state="${STATE_FILE:-}" added="$1/managed-added.tsv"
    local removed="$1/managed-removed.tsv" mode tmp line path rest
    local tmp_add="" tmp_rem="" tmp_counts="" rc=0

    (( DRY_RUN )) && return 0
    [[ -n $state ]] || return 0

    if [[ -n $modules_csv || $scope != all ]]; then
        if [[ -r $added ]]; then
            tmp_add="$(mktemp)" || return 1
            while IFS= read -r line; do
                IFS=$'\t' read -r _ path rest <<<"$line"
                if snapshot_row_wanted "$path" "$modules_csv" "$scope"; then
                    printf '%s\n' "$line" >>"$tmp_add"
                fi
            done <"$added"
            added="$tmp_add"
        fi
        if [[ -r $removed ]]; then
            tmp_rem="$(mktemp)" || { [[ -n $tmp_add ]] && rm -f -- "$tmp_add"; return 1; }
            while IFS= read -r line; do
                IFS=$'\t' read -r _ path rest <<<"$line"
                if snapshot_row_wanted "$path" "$modules_csv" "$scope"; then
                    printf '%s\n' "$line" >>"$tmp_rem"
                fi
            done <"$removed"
            removed="$tmp_rem"
        fi
    fi

    if snapshot_has_managed_markers "$dir"; then
        if [[ ! -r $state && ! -r $added && ! -r $removed ]]; then
            [[ -n $tmp_add ]] && rm -f -- "$tmp_add"
            [[ -n $tmp_rem ]] && rm -f -- "$tmp_rem"
            return 0
        fi
        mode=""
        [[ -r $state ]] && mode="$(stat -c %a "$state" 2>/dev/null || true)"
        mkdir -p -- "$(dirname -- "$state")" || rc=$?
        tmp=""
        if (( rc == 0 )); then
            tmp="$(mktemp "$state.XXXXXX")" || rc=$?
        fi
        if (( rc == 0 )) && [[ -r $state ]]; then
            local added_view="$added"
            [[ -r $added ]] || added_view="/dev/null"
            awk '
                FILENAME == ARGV[1] { if ($0 != "") cnt[$0]++; next }
                { lines[++n] = $0 }
                END {
                    for (i = n; i >= 1; i--) {
                        if ((lines[i] in cnt) && cnt[lines[i]] > 0) {
                            cnt[lines[i]]--
                            continue
                        }
                        out[++m] = lines[i]
                    }
                    for (i = m; i >= 1; i--) print out[i]
                }
            ' "$added_view" "$state" >"$tmp" || rc=$?
        fi
        if (( rc == 0 )) && [[ -r $removed ]]; then
            # Re-append only the copies missing from the state file, so
            # repeating a module-filtered restore never duplicates rows.
            local state_view="$state"
            [[ -r $state ]] || state_view="/dev/null"
            awk '
                FILENAME == ARGV[1] {
                    if (!($0 in want)) order[++n] = $0
                    want[$0]++
                    next
                }
                { have[$0]++ }
                END {
                    for (i = 1; i <= n; i++) {
                        line = order[i]
                        for (j = have[line]; j < want[line]; j++) print line
                    }
                }
            ' "$removed" "$state_view" >>"$tmp" || rc=$?
        fi
        if (( rc == 0 )); then
            mv -f -- "$tmp" "$state" || rc=$?
        fi
        if (( rc == 0 )); then
            [[ -n $mode ]] && state_file_permissions "$state" "$mode"
        else
            [[ -n $tmp ]] && rm -f -- "$tmp"
        fi
        [[ -n $tmp_add ]] && rm -f -- "$tmp_add"
        [[ -n $tmp_rem ]] && rm -f -- "$tmp_rem"
        return "$rc"
    fi

    # Legacy snapshot without managed journals: drop one latest row per path
    # recorded by the snapshot (selected by scope/module filter).
    [[ -r $state ]] || return 0
    mode="$(stat -c %a "$state" 2>/dev/null || true)"
    tmp_counts="$(mktemp)" || return 1
    tmp="$(mktemp "$state.XXXXXX")" || { rm -f -- "$tmp_counts"; return 1; }
    while IFS=$'\t' read -r _ path _ _; do
        snapshot_row_wanted "$path" "$modules_csv" "$scope" &&
            printf '%s\n' "$path"
    done < <(snapshot_normalize_manifest "$dir") | sort | uniq -c |
        awk '{ count=$1; $1=""; sub(/^ /, ""); print $0 "\t" count }' >"$tmp_counts"
    awk -F'\t' '
        FILENAME == ARGV[1] { cnt[$1] = $2; next }
        { lines[++n] = $0 }
        END {
            for (i = n; i >= 1; i--) {
                split(lines[i], f, "\t")
                p = f[2]
                if ((p in cnt) && cnt[p] > 0) {
                    cnt[p]--
                    continue
                }
                out[++m] = lines[i]
            }
            for (i = m; i >= 1; i--) print out[i]
        }
    ' "$tmp_counts" "$state" >"$tmp" || {
        rm -f -- "$tmp" "$tmp_counts"
        return 1
    }
    rm -f -- "$tmp_counts"
    mv -f -- "$tmp" "$state" || { rm -f -- "$tmp"; return 1; }
    [[ -n $mode ]] && state_file_permissions "$state" "$mode"
    return 0
}

snapshot_is_pre_state() {
    local dir="$1"
    [[ -r $dir/restore-from.txt || -r $dir/uninstall-from.txt ]]
}

snapshot_is_undone() {
    local dir="$1" scope="${2:-all}"
    if [[ -r $dir/undone.txt ]]; then
        return 0
    fi
    case "$scope" in
        home)   [[ -r $dir/undone-home.txt ]] ;;
        system) [[ -r $dir/undone-system.txt ]] ;;
        *)      false ;;
    esac
}

snapshot_mark_undone() {
    local dir="$1" scope="${2:-all}"
    (( DRY_RUN )) && return 0
    case "$scope" in
        home)   : >"$dir/undone-home.txt" ;;
        system) : >"$dir/undone-system.txt" ;;
        *)      : >"$dir/undone.txt" ;;
    esac
}
