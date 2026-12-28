#!/usr/bin/env bash
# Snapshot engine: parent-first restore, multi-run undo chain, journaling
# before mutation and interrupted runs, non-empty created directories, and
# generated outputs (matugen, wallpaper state) recorded before they change.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

export DILL_DO_TS_DIR="$work/repo"
export REAL_HOME="$work/home"
export HOME="$work/home"
export XDG_CONFIG_HOME="$work/home/.config"
export XDG_STATE_HOME="$work/home/.local/state"
export XDG_DATA_HOME="$work/home/.local/share"
export DILL_DO_TS_BACKUP_DIR="$work/backups"
export STATE_DIR="$work/state"
export STATE_FILE="$STATE_DIR/managed.tsv"
export BACKUP_DIR="$DILL_DO_TS_BACKUP_DIR/2099-01-01_000001"
export ASSUME_YES=1 DRY_RUN=0 VERBOSE=0
export HOST_NAME=desktop CURSOR_THEME="" CURSOR_SIZE="" CONTROL_CENTER_BIND=""
export UI_FONT="" UI_SIZE="" MONO_FONT="" MONO_SIZE="" ICON_THEME="" GTK_THEME=""
export QT_UI_FONT5="" QT_UI_FONT6="" QT_MONO_FONT5="" QT_MONO_FONT6=""
export TERMINAL_APP="" TERMINAL_SERVICE=""

mkdir -p "$DILL_DO_TS_DIR/modules" "$DILL_DO_TS_DIR/assets/wallpapers"
printf 'fake image
' >"$DILL_DO_TS_DIR/assets/wallpapers/example.jpg"

# shellcheck source=/dev/null
source "$ROOT/lib/common.sh"
# shellcheck source=/dev/null
source "$ROOT/lib/tui.sh"
# shellcheck source=/dev/null
source "$ROOT/lib/restore.sh"
# shellcheck source=/dev/null
source "$ROOT/lib/theme.sh"
# shellcheck source=/dev/null
source "$ROOT/lib/wallpaper.sh"

reset_case() {
    rm -rf "$REAL_HOME" "$DILL_DO_TS_BACKUP_DIR" "$STATE_DIR"
    mkdir -p "$REAL_HOME/.config" "$DILL_DO_TS_BACKUP_DIR" "$STATE_DIR"
    BACKUP_DIR=""
}

begin_run() {
    local date="$1"
    BACKUP_DIR="$DILL_DO_TS_BACKUP_DIR/$date"
    mkdir -p "$BACKUP_DIR"
}

tree_snapshot() {
    local root="$1"
    (
        cd "$root" || exit 1
        find . -mindepth 1 -print0 | LC_ALL=C sort -z |
            while IFS= read -r -d '' p; do
                if [[ -L $p ]]; then
                    printf 'L\t%s\t%s\t%s\n' \
                        "$(stat -c %a -- "$p")" "$p" "$(readlink -- "$p")"
                elif [[ -d $p ]]; then
                    printf 'D\t%s\t%s\n' "$(stat -c %a -- "$p")" "$p"
                else
                    printf 'F\t%s\t%s\t%s\n' \
                        "$(stat -c %a -- "$p")" "$p" \
                        "$(sha256sum -- "$p" | cut -d' ' -f1)"
                fi
            done
    )
}

# --- 1. Phase B restores parents before children -----------------------------
reset_case
date="2099-01-01_000001"
begin_run "$date"
mkdir -p "$BACKUP_DIR/.config/parent"
printf 'parent extra\n' >"$BACKUP_DIR/.config/parent/extra.txt"
printf 'child\n' >"$BACKUP_DIR/.config/parent/child.txt"
chmod 0750 "$BACKUP_DIR/.config/parent"
chmod 0600 "$BACKUP_DIR/.config/parent/extra.txt"
chmod 0644 "$BACKUP_DIR/.config/parent/child.txt"
{
    printf 'op\tpath\ttype\tbackup\n'
    # Deliberately child first: restore must order by path depth, not manifest.
    printf 'moved\t%s\tfile\t%s\n' \
        "$REAL_HOME/.config/parent/child.txt" \
        "$BACKUP_DIR/.config/parent/child.txt"
    printf 'moved\t%s\tdir\t%s\n' \
        "$REAL_HOME/.config/parent" "$BACKUP_DIR/.config/parent"
} >"$BACKUP_DIR/manifest.tsv"
out="$(restore_run "$date" 2>&1)"
rc=$?
if ((rc == 0)) &&
    [[ $(stat -c %a "$REAL_HOME/.config/parent") == 750 ]] &&
    [[ -d $REAL_HOME/.config/parent && ! -L $REAL_HOME/.config/parent ]] &&
    [[ "$(cat "$REAL_HOME/.config/parent/extra.txt" 2>/dev/null)" == "parent extra" ]] &&
    [[ $(stat -c %a "$REAL_HOME/.config/parent/extra.txt") == 600 ]] &&
    [[ "$(cat "$REAL_HOME/.config/parent/child.txt" 2>/dev/null)" == "child" ]] &&
    [[ ! -e $REAL_HOME/.config/parent/parent ]]; then
    pass "restore puts parent directories back before their children"
else
    fail "parent-first restore: rc=$rc out=$out tree=$(tree_snapshot "$REAL_HOME")"
fi

# --- 2. Choosing X undoes every run from newest down to X ---------------------
reset_case
printf 'demo v1\n' >"$work/repo-demo-v1"
printf 'demo v2\n' >"$work/repo-demo-v2"
printf 'new conf\n' >"$work/repo-new.conf"
printf 'target one\n' >"$work/repo-target1.conf"
printf 'target two\n' >"$work/repo-target2.conf"
mkdir -p "$REAL_HOME/.config/keep"
printf 'keep old\n' >"$REAL_HOME/.config/keep/old.txt"
chmod 0750 "$REAL_HOME/.config/keep"
chmod 0600 "$REAL_HOME/.config/keep/old.txt"
printf 'user demo\n' >"$REAL_HOME/.config/demo.conf"
chmod 0640 "$REAL_HOME/.config/demo.conf"
ln -s ../missing-target "$REAL_HOME/.config/theme-link"
baseline="$(tree_snapshot "$REAL_HOME")"

date1="2099-01-01_000001"
begin_run "$date1"
copy_file "$work/repo-demo-v1" "$REAL_HOME/.config/demo.conf" 0644
link_path "$work/repo-new.conf" "$REAL_HOME/.config/newdir/new.conf"
link_path "$work/repo-target1.conf" "$REAL_HOME/.config/theme-link"
copy_file "$work/repo-new.conf" "$REAL_HOME/.config/keep/new.conf" 0600
after_run1="$(tree_snapshot "$REAL_HOME")"
orig_demo="$(managed_original_for "$REAL_HOME/.config/demo.conf")"
orig_link="$(managed_original_for "$REAL_HOME/.config/theme-link")"

date2="2099-01-01_000002"
begin_run "$date2"
copy_file "$work/repo-demo-v2" "$REAL_HOME/.config/demo.conf" 0644
link_path "$work/repo-target2.conf" "$REAL_HOME/.config/theme-link"
sha="$(sha256sum "$work/repo-demo-v2" | cut -d' ' -f1)"
row="$(awk -F'\t' -v p="$REAL_HOME/.config/demo.conf" '$2==p { line=$0 } END { print line }' "$STATE_FILE")"
IFS=$'\t' read -r kind path source digest original <<<"$row"
link_row="$(awk -F'\t' -v p="$REAL_HOME/.config/theme-link" '$2==p { line=$0 } END { print line }' "$STATE_FILE")"
IFS=$'\t' read -r _ _ _ _ original_link <<<"$link_row"
if [[ $kind == copy && $path == "$REAL_HOME/.config/demo.conf" &&
    $source == "$work/repo-demo-v2" && $digest == "$sha" && $original == "$orig_demo" ]] &&
    [[ $(cat "$orig_demo") == "user demo" ]] &&
    [[ $original_link == "$orig_link" && -L $orig_link ]] &&
    [[ $(readlink "$orig_link") == ../missing-target ]] &&
    [[ -L $DILL_DO_TS_BACKUP_DIR/$date2/.config/theme-link && $(readlink "$DILL_DO_TS_BACKUP_DIR/$date2/.config/theme-link") == "$work/repo-target1.conf" ]] &&
    [[ $(cat "$DILL_DO_TS_BACKUP_DIR/$date2/.config/demo.conf") == "demo v1" ]]; then
    pass "a later run keeps the original pointer and snapshots prior content for the chain"
else
    fail "second-run ownership: row=$row orig_demo=$orig_demo payload=$(cat "$DILL_DO_TS_BACKUP_DIR/$date2/.config/demo.conf" 2>&1)"
fi

restore_run "$date2" >/dev/null 2>&1
rc=$?
if ((rc == 0)) && [[ "$(tree_snapshot "$REAL_HOME")" == "$after_run1" ]]; then
    pass "restoring to the newest run undoes only that run"
else
    fail "restore newest run: rc=$rc diff=$(diff <(printf '%s\n' "$after_run1") <(tree_snapshot "$REAL_HOME") 2>&1)"
fi

restore_run "$date1" >/dev/null 2>&1
rc=$?
if ((rc == 0)) && [[ "$(tree_snapshot "$REAL_HOME")" == "$baseline" ]]; then
    pass "two installs then restore to the first returns the exact starting tree"
else
    fail "multi-run restore tree: rc=$rc diff=$(diff <(printf '%s\n' "$baseline") <(tree_snapshot "$REAL_HOME") 2>&1)"
fi
if ! grep -q "$REAL_HOME/.config/demo.conf" "$STATE_FILE" 2>/dev/null &&
    ! grep -q "$REAL_HOME/.config/newdir/new.conf" "$STATE_FILE" 2>/dev/null; then
    pass "restoring updates managed.tsv by removing undone rows"
else
    fail "managed.tsv after restore: $(cat "$STATE_FILE" 2>&1)"
fi

printf 'after restore edit\n' >"$REAL_HOME/.config/demo.conf"
restore_run "$date1" >/dev/null 2>&1
if [[ $(cat "$REAL_HOME/.config/demo.conf") == "after restore edit" ]]; then
    pass "restoring the same snapshot again does not undo it twice"
else
    fail "double undo: $(cat "$REAL_HOME/.config/demo.conf" 2>&1)"
fi

# --- 3. Journal before mutation; interrupted runs restore cleanly ------------
reset_case
printf 'user file\n' >"$REAL_HOME/.config/copied.conf"
chmod 0600 "$REAL_HOME/.config/copied.conf"
printf 'user link target\n' >"$REAL_HOME/.config/linked.conf"
printf 'repo copy\n' >"$work/repo-copy.conf"
printf 'repo link\n' >"$work/repo-link.conf"

stub_dir="$work/stub-bin"
mkdir -p "$stub_dir"
STUB_LOG="$work/stub.log"
: >"$STUB_LOG"
REAL_INSTALL="$(command -v install)"
REAL_LN="$(command -v ln)"
export STUB_LOG REAL_INSTALL REAL_LN
cat >"$stub_dir/install" <<'STUB'
#!/usr/bin/env bash
target="${!#}"
row="$(awk -F'\t' -v p="$target" 'NR>1 && $2==p { print $1 "\t" $4; exit }' \
    "$BACKUP_DIR/manifest.tsv" 2>/dev/null)"
if [[ -z $row ]]; then
    printf 'install:missing-row\n' >>"$STUB_LOG"
    exit 90
fi
op="${row%%$'\t'*}"
backup="${row#*$'\t'}"
if [[ $op != created && ( ! -e $backup && ! -L $backup ) ]]; then
    printf 'install:missing-payload\n' >>"$STUB_LOG"
    exit 91
fi
printf 'install:ok\n' >>"$STUB_LOG"
exec "$REAL_INSTALL" "$@"
STUB
cat >"$stub_dir/ln" <<'STUB'
#!/usr/bin/env bash
target="${!#}"
row="$(awk -F'\t' -v p="$target" 'NR>1 && $2==p { print $1 "\t" $4; exit }' \
    "$BACKUP_DIR/manifest.tsv" 2>/dev/null)"
if [[ -z $row ]]; then
    printf 'ln:missing-row\n' >>"$STUB_LOG"
    exit 90
fi
op="${row%%$'\t'*}"
backup="${row#*$'\t'}"
if [[ $op != created && ( ! -e $backup && ! -L $backup ) ]]; then
    printf 'ln:missing-payload\n' >>"$STUB_LOG"
    exit 91
fi
printf 'ln:ok\n' >>"$STUB_LOG"
exec "$REAL_LN" "$@"
STUB
chmod +x "$stub_dir/install" "$stub_dir/ln"

date="2099-01-01_000003"
begin_run "$date"
saved_path="$PATH"
PATH="$stub_dir:$PATH"
copy_file "$work/repo-copy.conf" "$REAL_HOME/.config/copied.conf" 0644
link_path "$work/repo-link.conf" "$REAL_HOME/.config/linked.conf"
PATH="$saved_path"
if [[ "$(cat "$REAL_HOME/.config/copied.conf")" == "repo copy" &&
    -L $REAL_HOME/.config/linked.conf &&
    "$(cat "$STUB_LOG")" == *"install:ok"* &&
    "$(cat "$STUB_LOG")" == *"ln:ok"* ]]; then
    pass "each change saves its payload and manifest row before touching the target"
else
    fail "journal before mutation: content=$(cat "$REAL_HOME/.config/copied.conf" 2>&1) log=$(tr '\n' '|' <"$STUB_LOG")"
fi

# An interrupted run whose last change never happened: the live file still
# equals the payload and a recorded created path is absent.
reset_case
printf 'still original\n' >"$REAL_HOME/.config/demo.conf"
chmod 0640 "$REAL_HOME/.config/demo.conf"
date="2099-01-01_000004"
begin_run "$date"
snapshot_journal_path "$REAL_HOME/.config/demo.conf" file
snapshot_record_created "$REAL_HOME/.config/never-created.conf" file
out="$(restore_run "$date" 2>&1)"
rc=$?
if ((rc == 0)) &&
    [[ "$(cat "$REAL_HOME/.config/demo.conf")" == "still original" ]] &&
    [[ $(stat -c %a "$REAL_HOME/.config/demo.conf") == 640 ]] &&
    [[ ! -e $REAL_HOME/.config/never-created.conf && ! -L $REAL_HOME/.config/never-created.conf ]] &&
    [[ $out != *"error:"* && $out != *"warning:"* ]]; then
    pass "restore copes with an interrupted run where the last change never happened"
else
    fail "interrupted run restore: rc=$rc out=$out"
fi

# --- 4. Non-empty created directories are kept with a warning -----------------
reset_case
printf 'user original\n' >"$REAL_HOME/.config/demo.conf"
chmod 0600 "$REAL_HOME/.config/demo.conf"
printf 'repo demo\n' >"$work/repo-demo.conf"
printf 'repo new\n' >"$work/repo-new.conf"
date="2099-01-01_000005"
begin_run "$date"
copy_file "$work/repo-demo.conf" "$REAL_HOME/.config/demo.conf" 0644
link_path "$work/repo-new.conf" "$REAL_HOME/.config/newdir/ours.conf"
printf 'program state\n' >"$REAL_HOME/.config/newdir/program.state"
out="$(restore_run "$date" 2>&1)"
rc=$?
if ((rc == 0)) &&
    [[ "$(cat "$REAL_HOME/.config/demo.conf")" == "user original" ]] &&
    [[ $(stat -c %a "$REAL_HOME/.config/demo.conf") == 600 ]] &&
    [[ -d $REAL_HOME/.config/newdir && ! -L $REAL_HOME/.config/newdir ]] &&
    [[ ! -e $REAL_HOME/.config/newdir/ours.conf && ! -L $REAL_HOME/.config/newdir/ours.conf ]] &&
    [[ "$(cat "$REAL_HOME/.config/newdir/program.state")" == "program state" ]] &&
    [[ $out == *"keeping non-empty created directory"* ]]; then
    pass "restore warns and keeps a non-empty created directory, then continues"
else
    fail "non-empty created dir: rc=$rc out=$out tree=$(tree_snapshot "$REAL_HOME")"
fi

# --- 4b. Whole-tree replacement journals existing paths as moved -------------
# Simulates the cursor repository theme install: old tree has an extra file,
# a same-name file, a nested directory, a symlink and non-default modes.
reset_case
tree_src="$work/tree-src"
tree_dst="$REAL_HOME/.local/share/icons/demo"
mkdir -p "$tree_src/cursors" "$tree_dst/cursors" "$tree_dst/keep"
mkdir -p "$tree_src/keep"
printf 'new index\n' >"$tree_src/index.theme"
printf 'new cursor\n' >"$tree_src/cursors/new"
printf 'unchanged\n' >"$tree_src/keep/same.txt"
printf 'mode only\n' >"$tree_src/keep/mode.txt"
chmod 0644 "$tree_src/keep/mode.txt"
printf 'old index\n' >"$tree_dst/index.theme"
printf 'old cursor\n' >"$tree_dst/cursors/old"
printf 'old extra\n' >"$tree_dst/old.txt"
printf 'old nested\n' >"$tree_dst/keep/nested.txt"
printf 'unchanged\n' >"$tree_dst/keep/same.txt"
printf 'mode only\n' >"$tree_dst/keep/mode.txt"
chmod 0600 "$tree_dst/keep/mode.txt"
ln -s ../old-target "$tree_dst/old-link"
chmod 0700 "$tree_dst"
chmod 0750 "$tree_dst/keep"
chmod 0600 "$tree_dst/index.theme" "$tree_dst/keep/nested.txt"
baseline="$(tree_snapshot "$REAL_HOME")"

# Interrupted right after journaling, before any replacement: restore is a no-op
# and must not delete the original same-name files listed as existing paths.
date="2099-01-01_000005"
begin_run "$date"
snapshot_journal_tree_replace "$tree_src" "$tree_dst"
if grep -q $'^created\t.*/index\.theme\t' "$BACKUP_DIR/manifest.tsv"; then
    fail "tree replacement reported an existing file as created"
elif ! grep -q $'^created\t.*/cursors/new\t' "$BACKUP_DIR/manifest.tsv"; then
    fail "tree replacement did not record the new-only file as created"
else
    pass "tree replacement journals existing paths as moved and new paths as created"
fi
restore_run "$date" >/dev/null 2>&1
rc=$?
if ((rc == 0)) && [[ "$(tree_snapshot "$REAL_HOME")" == "$baseline" ]]; then
    pass "restore after tree journaling but before replacement keeps the original tree"
else
    fail "pre-replacement tree restore: rc=$rc tree=$(tree_snapshot "$REAL_HOME")"
fi

# Completed replacement: restore clears new children, restores old files, extra
# files, symlink and directory modes exactly.
date="2099-01-01_000006"
begin_run "$date"
snapshot_journal_tree_replace "$tree_src" "$tree_dst"
rm -rf -- "$tree_dst"
cp -a -- "$tree_src" "$tree_dst"
chmod -R u+rwX,go+rX -- "$tree_dst"
restore_run "$date" >/dev/null 2>&1
rc=$?
if ((rc == 0)) && [[ "$(tree_snapshot "$REAL_HOME")" == "$baseline" ]]; then
    pass "completed tree replacement restores the exact original tree and modes"
else
    fail "tree replacement restore: rc=$rc tree=$(tree_snapshot "$REAL_HOME")"
fi

# Interrupted mid-copy: only part of the new tree exists; restore removes it and
# puts the original tree back.
date="2099-01-01_000007"
begin_run "$date"
snapshot_journal_tree_replace "$tree_src" "$tree_dst"
rm -rf -- "$tree_dst"
mkdir -p "$tree_dst/cursors"
printf 'partial new index\n' >"$tree_dst/index.theme"
printf 'partial new cursor\n' >"$tree_dst/cursors/new"
restore_run "$date" >/dev/null 2>&1
rc=$?
if ((rc == 0)) && [[ "$(tree_snapshot "$REAL_HOME")" == "$baseline" ]]; then
    pass "interrupted tree replacement restores the exact original tree"
else
    fail "interrupted tree replacement restore: rc=$rc tree=$(tree_snapshot "$REAL_HOME")"
fi

# Legacy target<TAB>backup rows are forgotten by path in the first column too.
reset_case
date="2099-01-01_000005"
begin_run "$date"
mkdir -p "$BACKUP_DIR/.config"
printf 'legacy old\n' >"$BACKUP_DIR/.config/legacy.conf"
printf 'target\tbackup\n%s\t%s\n' \
    "$REAL_HOME/.config/legacy.conf" "$BACKUP_DIR/.config/legacy.conf" \
    >"$BACKUP_DIR/manifest.tsv"
snapshot_forget_path "$REAL_HOME/.config/legacy.conf"
if [[ "$(cat "$BACKUP_DIR/manifest.tsv")" == "target"$'\t'"backup" ]] &&
    [[ ! -e $BACKUP_DIR/.config/legacy.conf ]]; then
    pass "snapshot_forget_path removes legacy target rows and their payload"
else
    fail "legacy forget: manifest=$(cat "$BACKUP_DIR/manifest.tsv") payload=$([[ -e $BACKUP_DIR/.config/legacy.conf ]] && echo present || echo absent)"
fi

# --- 5. Generated outputs are recorded before written -------------------------
# matugen outputs: existing file restored exactly, missing trees removed.
reset_case
mkdir -p "$REAL_HOME/.config/hypr" "$REAL_HOME/.config/matugen" \
    "$work/matugen-bin"
printf 'old colours\n' >"$REAL_HOME/.config/hypr/colors.lua"
chmod 0640 "$REAL_HOME/.config/hypr/colors.lua"
printf '/wallpapers/current.jpg\n' >"$work/wall.jpg"
printf '%s\n' "$work/wall.jpg" >"$REAL_HOME/.config/hypr/wallpaper.path"
cat >"$REAL_HOME/.config/matugen/config.toml" <<'EOF'
[templates.hyprland]
output_path = '~/.config/hypr/colors.lua'

[templates.newapp]
output_path = '~/.config/newapp/themes/colors.css'

[templates.obsidian]
output_path = '@HOME@/Obsidian/vault/.obsidian/snippets/matugen.css'
EOF
MATUGEN_LOG="$work/matugen.log"
: >"$MATUGEN_LOG"
export MATUGEN_LOG
export EXPECT_A="$REAL_HOME/.config/hypr/colors.lua"
export EXPECT_B="$REAL_HOME/.config/newapp/themes/colors.css"
export EXPECT_C="$REAL_HOME/Obsidian/vault/.obsidian/snippets/matugen.css"
cat >"$work/matugen-bin/matugen" <<'STUB'
#!/usr/bin/env bash
for p in "$EXPECT_A" "$EXPECT_B" "$EXPECT_C"; do
    row="$(awk -F'\t' -v p="$p" 'NR>1 && $2==p { print $1 "\t" $4; exit }' \
        "$BACKUP_DIR/manifest.tsv" 2>/dev/null)"
    if [[ -z $row ]]; then
        printf 'matugen:missing-row %s\n' "$p" >>"$MATUGEN_LOG"
        exit 90
    fi
    op="${row%%$'\t'*}"
    backup="${row#*$'\t'}"
    if [[ $op != created && ( ! -e $backup && ! -L $backup ) ]]; then
        printf 'matugen:missing-payload %s\n' "$p" >>"$MATUGEN_LOG"
        exit 91
    fi
done
printf 'matugen:ok\n' >>"$MATUGEN_LOG"
printf 'new colours\n' >"$EXPECT_A"
mkdir -p "$(dirname "$EXPECT_B")" "$(dirname "$EXPECT_C")"
printf 'new css\n' >"$EXPECT_B"
printf 'new snippet\n' >"$EXPECT_C"
STUB
cat >"$work/matugen-bin/pkill" <<'STUB'
#!/usr/bin/env bash
exit 0
STUB
chmod +x "$work/matugen-bin/matugen" "$work/matugen-bin/pkill"
date="2099-01-01_000006"
begin_run "$date"
saved_path="$PATH"
PATH="$work/matugen-bin:$PATH"
out="$(generate_theme_if_possible 2>&1)"
rc=$?
PATH="$saved_path"
if ((rc == 0)) &&
    [[ "$(cat "$MATUGEN_LOG")" == "matugen:ok" ]] &&
    [[ "$(cat "$EXPECT_A")" == "new colours" && -f $EXPECT_B && -f $EXPECT_C ]]; then
    pass "matugen outputs are journaled before matugen runs"
else
    fail "matugen journal order: rc=$rc out=$out log=$(tr '\n' '|' <"$MATUGEN_LOG")"
fi
restore_run "$date" >/dev/null 2>&1
rc=$?
if ((rc == 0)) &&
    [[ "$(cat "$EXPECT_A")" == "old colours" ]] &&
    [[ $(stat -c %a "$EXPECT_A") == 640 ]] &&
    [[ ! -e $EXPECT_B && ! -e $EXPECT_C ]] &&
    [[ ! -e $REAL_HOME/.config/newapp && ! -e $REAL_HOME/Obsidian ]] &&
    [[ "$(cat "$REAL_HOME/.config/hypr/wallpaper.path")" == "$work/wall.jpg" ]]; then
    pass "restoring matugen outputs returns the exact prior files and removes new trees"
else
    fail "matugen restore: rc=$rc a=$(cat "$EXPECT_A" 2>&1) mode=$(stat -c %a "$EXPECT_A" 2>&1) b=$([[ -e $EXPECT_B ]] && echo present || echo absent) c=$([[ -e $EXPECT_C ]] && echo present || echo absent)"
fi

# --- 5b. Unchanged matugen outputs leave no backup row or noise -------------
reset_case
mkdir -p "$REAL_HOME/.config/hypr" "$REAL_HOME/.config/matugen" \
    "$work/matugen-same-bin"
printf '/wallpapers/current.jpg\n' >"$work/wall.jpg"
printf '%s\n' "$work/wall.jpg" >"$REAL_HOME/.config/hypr/wallpaper.path"
cat >"$REAL_HOME/.config/matugen/config.toml" <<'EOF'
[templates.hyprland]
output_path = '~/.config/hypr/colors.lua'
EOF
colors="$REAL_HOME/.config/hypr/colors.lua"
printf 'same palette\n' >"$colors"
chmod 0640 "$colors"
cat >"$work/matugen-same-bin/matugen" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "${MATUGEN_CONTENT:-same palette}" >"$EXPECT_COLORS"
STUB
cat >"$work/matugen-same-bin/pkill" <<'STUB'
#!/usr/bin/env bash
exit 0
STUB
chmod +x "$work/matugen-same-bin/"*
export EXPECT_COLORS="$colors"
date="2099-01-01_000006"
begin_run "$date"
saved_path="$PATH"
PATH="$work/matugen-same-bin:$PATH"
out="$(generate_theme_if_possible 2>&1)"
rc=$?
PATH="$saved_path"
if ((rc == 0)) &&
    [[ $out != *'backup:'* ]] &&
    [[ $(awk -F'\t' -v p="$colors" 'NR>1 && $2==p' "$BACKUP_DIR/manifest.tsv" | wc -l) == 0 ]] &&
    [[ ! -e $BACKUP_DIR/.config/hypr/colors.lua ]]; then
    pass "unchanged matugen output is not backed up and logs no backup line"
else
    fail "unchanged matugen output: rc=$rc out=$out manifest=$(cat "$BACKUP_DIR/manifest.tsv")"
fi

# A changed output keeps its backup payload and is restorable.
date="2099-01-01_000007"
begin_run "$date"
saved_path="$PATH"
PATH="$work/matugen-same-bin:$PATH"
export MATUGEN_CONTENT="changed palette"
out="$(generate_theme_if_possible 2>&1)"
rc=$?
unset MATUGEN_CONTENT
PATH="$saved_path"
backup="$BACKUP_DIR/.config/hypr/colors.lua"
if ((rc == 0)) &&
    [[ "$(cat "$colors")" == "changed palette" ]] &&
    [[ $out == *"backup: $colors -> $backup"* ]] &&
    [[ "$(cat "$backup" 2>/dev/null)" == "same palette" ]]; then
    backup_ok=1
else
    backup_ok=0
fi
restore_run "$date" >/dev/null 2>&1
rc=$?
if ((backup_ok)) && ((rc == 0)) &&
    [[ "$(cat "$colors")" == "same palette" ]] &&
    [[ $(stat -c %a "$colors") == 640 ]]; then
    pass "changed matugen output logs its backup and restores exactly"
else
    fail "changed matugen output: backup_ok=$backup_ok rc=$rc out=$out content=$(cat "$colors" 2>&1)"
fi

# Output already journaled earlier in the run: unchanged by matugen suppresses
# a new backup line, changed keeps reporting the original backup.
reset_case
mkdir -p "$REAL_HOME/.config/hypr" "$REAL_HOME/.config/matugen" \
    "$work/matugen-owned-bin"
printf '/wallpapers/current.jpg\n' >"$work/wall.jpg"
printf '%s\n' "$work/wall.jpg" >"$REAL_HOME/.config/hypr/wallpaper.path"
cat >"$REAL_HOME/.config/matugen/config.toml" <<'EOF'
[templates.hyprland]
output_path = '~/.config/hypr/colors.lua'
EOF
colors="$REAL_HOME/.config/hypr/colors.lua"
printf 'original palette\n' >"$colors"
chmod 0640 "$colors"
export EXPECT_COLORS="$colors"
cat >"$work/matugen-owned-bin/matugen" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "${MATUGEN_CONTENT:-original palette}" >"$EXPECT_COLORS"
STUB
cat >"$work/matugen-owned-bin/pkill" <<'STUB'
#!/usr/bin/env bash
exit 0
STUB
chmod +x "$work/matugen-owned-bin/"*
date="2099-01-01_000008"
begin_run "$date"
saved_path="$PATH"
PATH="$work/matugen-owned-bin:$PATH"
# Simulate an earlier writer journaling the same path in this snapshot.
backup_path "$colors" >/dev/null 2>&1
export MATUGEN_CONTENT="original palette"
out="$(generate_theme_if_possible 2>&1)"
rc=$?
if ((rc == 0)) && [[ $out != *"backup: $colors"* ]]; then
    pass "already-journaled matugen output unchanged by matugen adds no backup line"
else
    fail "already-journaled unchanged output: rc=$rc out=$out"
fi
export MATUGEN_CONTENT="changed palette"
out="$(generate_theme_if_possible 2>&1)"
rc=$?
unset MATUGEN_CONTENT
PATH="$saved_path"
if ((rc == 0)) && [[ $out == *"backup: $colors -> $BACKUP_DIR/.config/hypr/colors.lua"* ]]; then
    pass "already-journaled matugen output changed by matugen still reports its backup"
else
    fail "already-journaled changed output: rc=$rc out=$out"
fi

# An earlier created row has backup "-"; matugen must not log that as a path.
reset_case
mkdir -p "$REAL_HOME/.config/hypr" "$REAL_HOME/.config/matugen" \
    "$work/matugen-created-bin"
printf '/wallpapers/current.jpg\n' >"$work/wall.jpg"
printf '%s\n' "$work/wall.jpg" >"$REAL_HOME/.config/hypr/wallpaper.path"
cat >"$REAL_HOME/.config/matugen/config.toml" <<'EOF'
[templates.hyprland]
output_path = '~/.config/hypr/new-colors.lua'
EOF
new_colors="$REAL_HOME/.config/hypr/new-colors.lua"
export EXPECT_COLORS="$new_colors"
cat >"$work/matugen-created-bin/matugen" <<'STUB'
#!/usr/bin/env bash
printf 'fresh palette\n' >"$EXPECT_COLORS"
STUB
cat >"$work/matugen-created-bin/pkill" <<'STUB'
#!/usr/bin/env bash
exit 0
STUB
chmod +x "$work/matugen-created-bin/"*
date="2099-01-01_000009"
begin_run "$date"
saved_path="$PATH"
PATH="$work/matugen-created-bin:$PATH"
snapshot_record_created "$new_colors" file
out="$(generate_theme_if_possible 2>&1)"
rc=$?
PATH="$saved_path"
if ((rc == 0)) && [[ $out != *"backup: $new_colors -> -"* ]]; then
    pass "created earlier row does not produce a bogus backup path"
else
    fail "created earlier row log: rc=$rc out=$out"
fi

# A matugen output symlink is backed up together with its target content.
reset_case
mkdir -p "$REAL_HOME/.config/hypr" "$REAL_HOME/.config/shared" \
    "$REAL_HOME/.config/matugen" "$work/matugen-link-bin"
printf '/wallpapers/current.jpg\n' >"$work/wall.jpg"
printf '%s\n' "$work/wall.jpg" >"$REAL_HOME/.config/hypr/wallpaper.path"
printf 'shared old palette\n' >"$REAL_HOME/.config/shared/palette.conf"
chmod 0640 "$REAL_HOME/.config/shared/palette.conf"
ln -s ../shared/palette.conf "$REAL_HOME/.config/hypr/colors.lua"
cat >"$REAL_HOME/.config/matugen/config.toml" <<'EOF'
[templates.hyprland]
output_path = '~/.config/hypr/colors.lua'
EOF
cat >"$work/matugen-link-bin/matugen" <<'STUB'
#!/usr/bin/env bash
printf 'shared new palette\n' >"$HOME/.config/hypr/colors.lua"
STUB
cat >"$work/matugen-link-bin/pkill" <<'STUB'
#!/usr/bin/env bash
exit 0
STUB
chmod +x "$work/matugen-link-bin/"*
date="2099-01-01_000009"
begin_run "$date"
saved_path="$PATH"
PATH="$work/matugen-link-bin:$PATH"
out="$(generate_theme_if_possible 2>&1)"
rc=$?
PATH="$saved_path"
link_ok=0
if ((rc == 0)) &&
    [[ -L $REAL_HOME/.config/hypr/colors.lua ]] &&
    [[ "$(cat "$REAL_HOME/.config/shared/palette.conf")" == "shared new palette" ]]; then
    link_ok=1
fi
restore_run "$date" >/dev/null 2>&1
rc=$?
if ((link_ok)) && ((rc == 0)) &&
    [[ -L $REAL_HOME/.config/hypr/colors.lua ]] &&
    [[ "$(cat "$REAL_HOME/.config/shared/palette.conf")" == "shared old palette" ]] &&
    [[ $(stat -c %a "$REAL_HOME/.config/shared/palette.conf") == 640 ]]; then
    pass "matugen output symlink restores both the link and its target content"
else
    fail "matugen output symlink: link_ok=$link_ok rc=$rc out=$out target=$(cat "$REAL_HOME/.config/shared/palette.conf" 2>&1)"
fi

# Wallpaper state written by the installer is journaled too.
reset_case
mkdir -p "$REAL_HOME/.config/hypr"
printf 'old choice\n' >"$REAL_HOME/.config/hypr/wallpaper.path"
chmod 0600 "$REAL_HOME/.config/hypr/wallpaper.path"
baseline="$(tree_snapshot "$REAL_HOME")"
date="2099-01-01_000007"
begin_run "$date"
install_default_wallpaper >/dev/null 2>&1
rc=$?
if ((rc == 0)) &&
    [[ "$(cat "$REAL_HOME/.config/hypr/wallpaper.path")" == "$REAL_HOME/.local/share/wallpapers/dill-do-ts/example.jpg" ]] &&
    [[ -f $REAL_HOME/.local/share/wallpapers/dill-do-ts/example.jpg ]]; then
    install_ok=1
else
    install_ok=0
fi
out="$(restore_run "$date" 2>&1)"
rc=$?
if ((install_ok)) && ((rc == 0)) && [[ "$(tree_snapshot "$REAL_HOME")" == "$baseline" ]]; then
    pass "wallpaper state and installed image are restored exactly"
else
    fail "wallpaper restore: rc=$rc out=$out tree=$(tree_snapshot "$REAL_HOME")"
fi

# --- prune scans the backup root and counts non-file payload entries --------
reset_case
root="$DILL_DO_TS_BACKUP_DIR"
dir_snap="$root/2099-01-01_000001"
lnk_snap="$root/2099-01-01_000002"
created_snap="$root/2099-01-01_000003"
managed_snap="$root/2099-01-01_000004"
empty_snap="$root/2099-01-01_000005"
mkdir -p "$dir_snap/.config/empty-dir"
{
    printf 'op\tpath\ttype\tbackup\n'
    printf 'moved\t%s\tdir\t%s\n' "$REAL_HOME/.config/empty-dir" "$dir_snap/.config/empty-dir"
} >"$dir_snap/manifest.tsv"
mkdir -p "$lnk_snap/.config"
ln -s "$work/external-target" "$lnk_snap/.config/link"
{
    printf 'op\tpath\ttype\tbackup\n'
    printf 'moved\t%s\tsymlink\t%s\n' "$REAL_HOME/.config/link" "$lnk_snap/.config/link"
} >"$lnk_snap/manifest.tsv"
mkdir -p "$created_snap"
{
    printf 'op\tpath\ttype\tbackup\n'
    printf 'created\t%s\tfile\t-\n' "$REAL_HOME/.config/created-only.conf"
} >"$created_snap/manifest.tsv"
mkdir -p "$managed_snap"
printf 'op\tpath\ttype\tbackup\n' >"$managed_snap/manifest.tsv"
printf 'link\t%s\t%s\t-\t-\n' "$REAL_HOME/.config/x" "$work/repo-x" \
    >"$managed_snap/managed-added.tsv"
mkdir -p "$empty_snap"
printf 'op\tpath\ttype\tbackup\n' >"$empty_snap/manifest.tsv"
BACKUP_DIR="$dir_snap"
prune_empty_backups >/dev/null 2>&1
if [[ -d $dir_snap/.config/empty-dir && -L $lnk_snap/.config/link &&
    -d $created_snap && -d $managed_snap && ! -e $empty_snap ]]; then
    pass "prune scans the backup root and keeps directory, symlink, created and managed backups"
else
    fail "prune: dir=$([[ -d $dir_snap/.config/empty-dir ]] && echo kept || echo lost) link=$([[ -L $lnk_snap/.config/link ]] && echo kept || echo lost) created=$([[ -d $created_snap ]] && echo kept || echo lost) managed=$([[ -d $managed_snap ]] && echo kept || echo lost) empty=$([[ -e $empty_snap ]] && echo kept || echo deleted)"
fi

# --- old target/backup manifests stay readable for directories and symlinks -
reset_case
date="2099-01-01_000009"
snap="$DILL_DO_TS_BACKUP_DIR/$date"
mkdir -p "$snap/.config/legacy-dir"
printf 'legacy inner\n' >"$snap/.config/legacy-dir/inner.txt"
chmod 0700 "$snap/.config/legacy-dir"
chmod 0600 "$snap/.config/legacy-dir/inner.txt"
ln -s ../legacy-target "$snap/.config/legacy-link"
{
    printf 'target\tbackup\n'
    printf '%s\t%s\n' "$REAL_HOME/.config/legacy-dir" "$snap/.config/legacy-dir"
    printf '%s\t%s\n' "$REAL_HOME/.config/legacy-link" "$snap/.config/legacy-link"
} >"$snap/manifest.tsv"
out="$(restore_run "$date" 2>&1)"
rc=$?
if ((rc == 0)) &&
    [[ -d $REAL_HOME/.config/legacy-dir ]] &&
    [[ $(stat -c %a "$REAL_HOME/.config/legacy-dir") == 700 ]] &&
    [[ "$(cat "$REAL_HOME/.config/legacy-dir/inner.txt")" == "legacy inner" ]] &&
    [[ $(stat -c %a "$REAL_HOME/.config/legacy-dir/inner.txt") == 600 ]] &&
    [[ -L $REAL_HOME/.config/legacy-link ]] &&
    [[ $(readlink "$REAL_HOME/.config/legacy-link") == ../legacy-target ]]; then
    pass "legacy backups with directories and symlinks remain restorable"
else
    fail "legacy restore: rc=$rc out=$out tree=$(tree_snapshot "$REAL_HOME")"
fi

# --- /etc restore is reachable with DO_SYSTEM=0, and sudo only touches system -
reset_case
date="2099-01-01_000010"
snap="$DILL_DO_TS_BACKUP_DIR/$date"
mkdir -p "$snap/etc" "$snap/usr/local/bin" "$snap/.config"
printf 'etc original\n' >"$snap/etc/dill-do-ts-test.conf"
printf 'usr local original\n' >"$snap/usr/local/bin/dill-do-ts-test"
printf 'home original\n' >"$snap/.config/demo.conf"
{
    printf 'op\tpath\ttype\tbackup\n'
    printf 'moved\t/etc/dill-do-ts-test.conf\tfile\t%s\n' "$snap/etc/dill-do-ts-test.conf"
    printf 'moved\t/usr/local/bin/dill-do-ts-test\tfile\t%s\n' "$snap/usr/local/bin/dill-do-ts-test"
    printf 'moved\t%s\tfile\t%s\n' "$REAL_HOME/.config/demo.conf" "$snap/.config/demo.conf"
} >"$snap/manifest.tsv"
out="$( ( export DRY_RUN=1 DO_SYSTEM=0 RESTORE_EUID=1000; restore_run "$date" ) 2>&1 )"
rc=$?
if ((rc == 0)) &&
    [[ $out == *"[dry-run] restore /etc/dill-do-ts-test.conf"* ]] &&
    [[ $out == *"[dry-run] restore /usr/local/bin/dill-do-ts-test"* ]] &&
    [[ $out == *"[dry-run] restore $REAL_HOME/.config/demo.conf"* ]] &&
    [[ $out != *"skipping"* ]]; then
    pass "/etc and /usr/local restore is reachable with DO_SYSTEM=0"
else
    fail "system restore reachability: rc=$rc out=$out"
fi

out="$( ( export DRY_RUN=1 DO_SYSTEM=0 RESTORE_EUID=0; restore_run "$date" ) 2>&1 )"
rc=$?
if ((rc == 0)) &&
    [[ $out == *"skipping 1 home path(s) under sudo"* ]] &&
    [[ $out == *"[dry-run] restore /etc/dill-do-ts-test.conf"* ]] &&
    [[ $out != *"[dry-run] restore $REAL_HOME/.config/demo.conf"* ]]; then
    pass "under root restore touches only /etc and /usr/local rows"
else
    fail "root restore scope: rc=$rc out=$out"
fi

reset_case
date="2099-01-01_000011"
snap="$DILL_DO_TS_BACKUP_DIR/$date"
mkdir -p "$snap/etc" "$snap/.config"
printf 'etc original\n' >"$snap/etc/dill-do-ts-test.conf"
printf 'home original\n' >"$snap/.config/demo.conf"
{
    printf 'op\tpath\ttype\tbackup\n'
    printf 'moved\t/etc/dill-do-ts-test.conf\tfile\t%s\n' "$snap/etc/dill-do-ts-test.conf"
    printf 'moved\t%s\tfile\t%s\n' "$REAL_HOME/.config/demo.conf" "$snap/.config/demo.conf"
} >"$snap/manifest.tsv"
SUDO_LOG="$work/sudo.log"
: >"$SUDO_LOG"
export SUDO_LOG
cat >"$work/sudo-stub" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$SUDO_LOG"
exit 0
STUB
chmod +x "$work/sudo-stub"
SUDO_BIN="$work/sudo-stub"
export SUDO_BIN
out="$(restore_run "$date" 2>&1)"
rc=$?
if ((rc == 0)) &&
    [[ "$(cat "$REAL_HOME/.config/demo.conf")" == "home original" ]] &&
    [[ "$(cat "$SUDO_LOG")" == *"RESTORE_CONFIRMED=1"* ]] &&
    [[ "$(cat "$SUDO_LOG")" == *"$date"* ]] &&
    [[ "$(cat "$SUDO_LOG")" == *"system"* ]]; then
    pass "a sudo restore runs system rows in a root process while home rows stay with the user"
else
    fail "sudo split restore: rc=$rc out=$out sudo=$(cat "$SUDO_LOG" 2>&1) home=$(cat "$REAL_HOME/.config/demo.conf" 2>&1)"
fi
unset SUDO_BIN

# --- repeating a module-filtered restore does not duplicate managed rows ----
reset_case
mkdir -p "$DILL_DO_TS_DIR/modules/demo/.config" "$work/demo-managed"
printf 'x\n' >"$DILL_DO_TS_DIR/modules/demo/.config/demo.conf"
state_row="$(printf 'copy\t%s\t%s\t-\t-' "$REAL_HOME/.config/demo.conf" "$work/repo-demo.conf")"
: >"$STATE_FILE"
date="2099-01-01_000012"
begin_run "$date"
printf 'op\tpath\ttype\tbackup\n' >"$BACKUP_DIR/manifest.tsv"
printf '%s\n' "$state_row" >"$BACKUP_DIR/managed-removed.tsv"
snapshot_update_managed "$BACKUP_DIR" demo all
snapshot_update_managed "$BACKUP_DIR" demo all
if [[ $(grep -cF -- "$state_row" "$STATE_FILE") == 1 ]]; then
    pass "repeating a module-filtered restore keeps one managed row"
else
    fail "repeated module restore state: $(cat "$STATE_FILE" 2>&1)"
fi


# --- a module-filtered restore still reverts the ownership marker -----------
reset_case
marker="$REAL_HOME/.local/state/dill-do-ts/owned-folders.tsv"
mkdir -p "$(dirname -- "$marker")"
printf 'marker current\n' >"$marker"
date="2099-01-01_000013"
begin_run "$date"
{
    printf 'op\tpath\ttype\tbackup\n'
    printf 'created\t%s\tfile\t-\n' "$marker"
} >"$BACKUP_DIR/manifest.tsv"
out="$(restore_run "$date" waybar 2>&1)"
rc=$?
if ((rc == 0)) && [[ ! -e $marker ]]; then
    pass "a module-filtered restore still removes the ownership marker"
else
    fail "module-filtered marker restore: rc=$rc out=$out marker=$([[ -e $marker ]] && cat "$marker")"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
