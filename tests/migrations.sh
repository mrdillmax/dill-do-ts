#!/usr/bin/env bash
# Migrations: gaps only, ordered, dry-run safe, failure keeps the old version.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

export DOTFILES_DIR="$ROOT"
STATE_DIR="$work/state"
STATE_FILE="$STATE_DIR/managed.tsv"
BACKUP_DIR="$work/backup"
MIGRATIONS_DIR="$work/migrations"
mkdir -p "$STATE_DIR" "$BACKUP_DIR" "$MIGRATIONS_DIR"
printf 'target\tbackup\n' >"$BACKUP_DIR/manifest.tsv"
# shellcheck source=/dev/null
source "$ROOT/lib/common.sh"
# shellcheck source=/dev/null
source "$ROOT/lib/migrate.sh"

printf '2\n' >"$work/repo-version"
repo_file="$work/repo-version"

cat >"$MIGRATIONS_DIR/0001-one.sh" <<'EOF'
#!/usr/bin/env bash
# first migration
set -euo pipefail
printf 'one\n' >>"$MIGRATION_LOG"
EOF
cat >"$MIGRATIONS_DIR/0002-two.sh" <<'EOF'
#!/usr/bin/env bash
# second migration
set -euo pipefail
printf 'two\n' >>"$MIGRATION_LOG"
if [ "${FAIL_AT:-}" = two ]; then exit 1; fi
EOF
chmod +x "$MIGRATIONS_DIR"/*.sh

export MIGRATION_LOG="$work/log"

# A tiny env override for the fixture version file.
repo_version() { tr -d '[:space:]' <"$repo_file"; }

: >"$MIGRATION_LOG"
( ASSUME_YES=1 run_migrations ) >/dev/null 2>&1
if [[ $(tr -d '[:space:]' <"$STATE_DIR/version" 2>/dev/null) == 2 && ! -s $MIGRATION_LOG ]]; then
    pass "a fresh clone stamps the current version and runs nothing"
else
    fail "fresh clone: $(cat "$STATE_DIR/version" 2>/dev/null) / $(cat "$MIGRATION_LOG" 2>/dev/null)"
fi

printf 'kind\tpath\tsource\n' >"$STATE_FILE"
rm -f "$STATE_DIR/version"
: >"$MIGRATION_LOG"
( ASSUME_YES=1 run_migrations ) >/dev/null 2>&1
if [[ $(tr -d '[:space:]' <"$STATE_DIR/version") == 2 && $(cat "$MIGRATION_LOG") == $'one\ntwo' ]]; then
    pass "pre-framework state runs every migration in order"
else
    fail "order/version: $(cat "$MIGRATION_LOG" 2>/dev/null) / $(cat "$STATE_DIR/version" 2>/dev/null)"
fi

printf '1\n' >"$STATE_DIR/version"
: >"$MIGRATION_LOG"
( ASSUME_YES=1 run_migrations ) >/dev/null 2>&1
if [[ $(cat "$MIGRATION_LOG") == two ]]; then
    pass "only the missing gap runs"
else
    fail "gap log: $(cat "$MIGRATION_LOG")"
fi

# install.sh runs with set -euo pipefail -E and an ERR trap, so a non-zero
# exit from an empty range would print a false error on every install.
if out="$( ( set -euo pipefail; pending_migrations 2 2 ) 2>&1 )"; then
    pass "an empty migration range exits 0"
else
    fail "empty range exited non-zero: $out"
fi

: >"$MIGRATION_LOG"
printf '0\n' >"$STATE_DIR/version"
out="$( ( DRY_RUN=1 run_migrations ) 2>&1 )"
if [[ $out == *"0001"* && ! -s $MIGRATION_LOG ]]; then
    pass "dry-run lists migrations and runs none"
else
    fail "dry-run output: $out"
fi

printf '0\n' >"$STATE_DIR/version"
if ( FAIL_AT=two ASSUME_YES=1 run_migrations ) >/dev/null 2>&1; then
    fail "a failing migration reported success"
else
    pass "a failing migration fails the run"
fi
if [[ $(tr -d '[:space:]' <"$STATE_DIR/version") == 0 ]]; then
    pass "a failed run keeps the old version"
else
    fail "version advanced after failure: $(cat "$STATE_DIR/version")"
fi

printf '9\n' >"$STATE_DIR/version"
out="$( ( ASSUME_YES=1 run_migrations ) 2>&1 )"
if [[ $out == *"newer"* && $(tr -d '[:space:]' <"$STATE_DIR/version") == 9 ]]; then
    pass "a newer stored version warns and is left alone"
else
    fail "downgrade output: $out"
fi

# The real 0001 upgrades three columns, idempotently.
printf 'link\t/home/x/.config/a\t/repo/a\n' >"$STATE_FILE"
chmod 0640 "$STATE_FILE"
export REAL_HOME="$work/home"
mkdir -p "$REAL_HOME"
env DOTFILES_DIR="$ROOT" REAL_HOME="$REAL_HOME" STATE_DIR="$STATE_DIR" \
    STATE_FILE="$STATE_FILE" BACKUP_DIR="$BACKUP_DIR" \
    bash "$ROOT/migrations/0001-managed-tsv-v2.sh"
if [[ $(awk -F'\t' 'NR==1{print NF}' "$STATE_FILE") == 5 ]]; then
    pass "0001 upgrades a three-column manifest"
else
    fail "0001 columns: $(head -n1 "$STATE_FILE")"
fi
before="$(sha256sum "$STATE_FILE" | cut -d' ' -f1)"
env DOTFILES_DIR="$ROOT" REAL_HOME="$REAL_HOME" STATE_DIR="$STATE_DIR" \
    STATE_FILE="$STATE_FILE" BACKUP_DIR="$BACKUP_DIR" \
    bash "$ROOT/migrations/0001-managed-tsv-v2.sh"
if [[ $(stat -c %a "$STATE_FILE") == 640 ]]; then
    pass "0001 keeps the manifest mode"
else
    fail "0001 mode: $(stat -c %a "$STATE_FILE")"
fi
if [[ $(sha256sum "$STATE_FILE" | cut -d' ' -f1) == "$before" ]]; then
    pass "0001 is idempotent"
else
    fail "0001 changed an already-upgraded manifest"
fi

# The real 0002 rewrites the source column out of the old modules/<name>/home/
# layout: this repository's old sources move up one level, every other column
# and every other source stays, and a second run changes nothing.
old_source="$ROOT/modules/hypr/home/.config/hypr/colors.lua"
new_source="$ROOT/modules/hypr/.config/hypr/colors.lua"
kept_source="$ROOT/modules/apps/.config/mozilla/firefox/p/user.css"
nested_source="$ROOT/modules/apps/.config/app/home/deep.conf"
printf 'link\t/home/x/.config/a\t%s\t-\t-\ncopy\t/home/x/.config/b\t%s\tabc\t-\nlink\t/home/x/.config/c\t-\t-\t-\nlink\t/home/x/.config/d\t%s\t-\t-\n' \
    "$old_source" "$kept_source" "$nested_source" >"$STATE_FILE"
manifest_before="$(wc -l <"$BACKUP_DIR/manifest.tsv")"
env DOTFILES_DIR="$ROOT" REAL_HOME="$REAL_HOME" STATE_DIR="$STATE_DIR" \
    STATE_FILE="$STATE_FILE" BACKUP_DIR="$BACKUP_DIR" \
    bash "$ROOT/migrations/0002-stow-classic-layout.sh"
if [[ $(awk -F'\t' 'NR==1{print $3}' "$STATE_FILE") == "$new_source" ]] &&
    [[ $(awk -F'\t' 'NR==2{print $3}' "$STATE_FILE") == "$kept_source" ]] &&
    [[ $(awk -F'\t' 'NR==3{print $3}' "$STATE_FILE") == "-" ]] &&
    [[ $(awk -F'\t' 'NR==4{print $3}' "$STATE_FILE") == "$nested_source" ]] &&
    [[ $(awk -F'\t' 'NR==1{print $2"|"$4"|"$5}' "$STATE_FILE") == "/home/x/.config/a|-|-" ]]; then
    pass "0002 rewrites only this repo's old source column"
else
    fail "0002 rewrite: $(cat "$STATE_FILE")"
fi
if [[ $(wc -l <"$BACKUP_DIR/manifest.tsv") == "$((manifest_before + 1))" ]]; then
    pass "0002 backs the manifest up before editing"
else
    fail "0002 backup: $(wc -l <"$BACKUP_DIR/manifest.tsv") vs $manifest_before"
fi
before="$(sha256sum "$STATE_FILE" | cut -d' ' -f1)"
manifest_before="$(wc -l <"$BACKUP_DIR/manifest.tsv")"
env DOTFILES_DIR="$ROOT" REAL_HOME="$REAL_HOME" STATE_DIR="$STATE_DIR" \
    STATE_FILE="$STATE_FILE" BACKUP_DIR="$BACKUP_DIR" \
    bash "$ROOT/migrations/0002-stow-classic-layout.sh"
if [[ $(sha256sum "$STATE_FILE" | cut -d' ' -f1) == "$before" &&
    $(wc -l <"$BACKUP_DIR/manifest.tsv") == "$manifest_before" ]]; then
    pass "0002 is idempotent"
else
    fail "0002 changed an already-migrated manifest"
fi


# The real 0003 stops an old hypr-float helper, removes its links, generated
# files and manifest rows, restores a backed-up original, and leaves user
# files and unrelated rows alone.
clean_home="$work/clean-home"
clean_state="$work/clean-state"
clean_backup="$work/clean-backup"
mkdir -p "$clean_home/.config/hypr" "$clean_home/.config/waybar" \
    "$clean_home/.config/hypr-float" "$clean_home/.local/bin" \
    "$clean_home/.local/state/dotfiles" "$clean_state" "$clean_backup"
printf 'target\tbackup\n' >"$clean_backup/manifest.tsv"
orig="$clean_backup/original/float.jsonc"
mkdir -p "$(dirname "$orig")"
printf 'user float config\n' >"$orig"
ln -s "$ROOT/modules/hypr-float/.config/waybar/float.jsonc" \
    "$clean_home/.config/waybar/float.jsonc"
ln -s "$ROOT/modules/hypr-float/.config/hypr/hypr-float.lua" \
    "$clean_home/.config/hypr/hypr-float.lua"
printf 'user helper\n' >"$clean_home/.local/bin/hypr-float.sh"
printf 'colors\n' >"$clean_home/.config/hypr-float/colors.css"
printf 'keep\n' >"$clean_home/.config/hypr-float/keep.txt"
for f in hypr-float.conf hypr-float-titlebar.pid hypr-float-titlebar.log \
    hypr-float-taskbar.pid hypr-float-taskbar.log; do
    printf 'x\n' >"$clean_home/.local/state/dotfiles/$f"
done
cp /bin/sleep "$clean_home/.local/bin/hypr-float-titlebar.py"
"$clean_home/.local/bin/hypr-float-titlebar.py" 60 &
float_pid=$!
printf 'link\t%s\t%s\t-\t%s\ncopy\t%s\t%s\tabc\t-\nlink\t%s\t%s\t-\t-\nlink\t%s\t%s\t-\t-\n' \
    "$clean_home/.config/waybar/float.jsonc" \
    "$ROOT/modules/hypr-float/.config/waybar/float.jsonc" "$orig" \
    "$clean_home/.config/hypr-float/colors.css" \
    "$ROOT/modules/hypr-float/.local/bin/hypr-float.sh" \
    "$clean_home/.config/hypr/hypr-float.lua" \
    "$ROOT/modules/hypr-float/.config/hypr/hypr-float.lua" \
    "$clean_home/keep.conf" "$ROOT/modules/kitty/.config/kitty/kitty.conf" \
    >"$clean_state/managed.tsv"
env DOTFILES_DIR="$ROOT" REAL_HOME="$clean_home" \
    XDG_CONFIG_HOME="$clean_home/.config" STATE_DIR="$clean_home/.local/state/dotfiles" \
    STATE_FILE="$clean_state/managed.tsv" BACKUP_DIR="$clean_backup" \
    bash "$ROOT/migrations/0003-remove-hypr-float.sh" >"$work/mig3.log" 2>&1
# A killed child stays a zombie until reaped; poll briefly so a missed kill is
# reported instead of blocking in wait for the sleep to end.
float_state=""
for _ in 1 2 3 4 5 6 7 8 9 10; do
    float_state=""
    if [[ -r /proc/$float_pid/stat ]]; then
        float_state="$(awk '{print $3}' "/proc/$float_pid/stat" 2>/dev/null || true)"
    fi
    [[ -z $float_state || $float_state == Z ]] && break
    sleep 0.1
done
if [[ -n $float_state && $float_state != Z ]]; then
    kill "$float_pid" 2>/dev/null || true
    alive=1
else
    alive=0
fi
wait "$float_pid" 2>/dev/null || true
if [[ -f $clean_home/.config/waybar/float.jsonc && ! -L $clean_home/.config/waybar/float.jsonc ]] &&
    [[ $(cat "$clean_home/.config/waybar/float.jsonc") == 'user float config' ]]; then
    pass "0003 restores the backed-up original over the stale link"
else
    fail "0003 original restore: $(ls -l "$clean_home/.config/waybar/float.jsonc" 2>&1)"
fi
if [[ ! -e $clean_home/.config/hypr/hypr-float.lua && ! -L $clean_home/.config/hypr/hypr-float.lua ]]; then
    pass "0003 removes stale module links"
else
    fail "0003 stale link remains"
fi
if [[ -f $clean_home/.local/bin/hypr-float.sh ]] &&
    [[ $(cat "$clean_home/.local/bin/hypr-float.sh") == 'user helper' ]]; then
    pass "0003 leaves a user-replaced regular file untouched"
else
    fail "0003 touched the user file"
fi
if [[ ! -e $clean_home/.config/hypr-float/colors.css &&
    -f $clean_home/.config/hypr-float/keep.txt &&
    ! -e $clean_home/.local/state/dotfiles/hypr-float.conf &&
    ! -e $clean_home/.local/state/dotfiles/hypr-float-taskbar.log ]]; then
    pass "0003 removes only the generated config and runtime state files"
else
    fail "0003 generated cleanup: $(find "$clean_home/.config/hypr-float" "$clean_home/.local/state/dotfiles" -type f | sort)"
fi
if ((alive == 0)); then
    pass "0003 stops the running hypr-float helper"
else
    fail "0003 helper process survived"
fi
if ! grep -q "$ROOT/modules/hypr-float/" "$clean_state/managed.tsv" &&
    grep -q "$clean_home/keep.conf" "$clean_state/managed.tsv"; then
    pass "0003 drops removed-module rows and keeps the rest"
else
    fail "0003 manifest: $(cat "$clean_state/managed.tsv")"
fi
before="$(sha256sum "$clean_state/managed.tsv" | cut -d' ' -f1)"
manifest_before="$(wc -l <"$clean_backup/manifest.tsv")"
env DOTFILES_DIR="$ROOT" REAL_HOME="$clean_home" \
    XDG_CONFIG_HOME="$clean_home/.config" STATE_DIR="$clean_home/.local/state/dotfiles" \
    STATE_FILE="$clean_state/managed.tsv" BACKUP_DIR="$clean_backup" \
    bash "$ROOT/migrations/0003-remove-hypr-float.sh" >"$work/mig3.log" 2>&1
if [[ $(sha256sum "$clean_state/managed.tsv" | cut -d' ' -f1) == "$before" &&
    $(wc -l <"$clean_backup/manifest.tsv") == "$manifest_before" ]]; then
    pass "0003 is idempotent"
else
    fail "0003 changed state on the second run"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
