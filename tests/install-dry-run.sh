#!/usr/bin/env bash
# install.sh --dry-run completes headlessly: the full path
# install_config_files -> install_packages_stage -> finish_install runs as
# [dry-run] plans and writes nothing. No other test runs the real installer
# end to end (menu.sh and bootstrap.sh stub it out), so installer edits had
# no suite cover for the headless path.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
# shellcheck source=/dev/null
source "$ROOT/tests/fixtures/install-dry-run.sh"
install_dry_run_stubs "$work"

rc=0
install_dry_run_exec "$work" "$ROOT" "$work/state" >"$work/run.log" 2>&1 || rc=$?
out="$(cat "$work/run.log")"

if ((rc == 0)); then
    pass "the headless dry run exits 0"
else
    fail "the headless dry run exits 0 (rc=$rc: $(tail -n 2 "$work/run.log" | tr '\n' '; '))"
fi

if [[ $out == *"[dry-run]"* ]]; then
    pass "the run prints its [dry-run] plan"
else
    fail "the run printed no [dry-run] plan: $(head -n 5 "$work/run.log")"
fi

if grep -q -- '--version-json' "$work/hyprland.log" 2>/dev/null; then
    pass "the Hyprland version gate ran"
else
    fail "the Hyprland version gate did not run"
fi

if grep -q -e '-Qq' "$work/pacman.log" 2>/dev/null; then
    pass "the package stage consulted the package database"
else
    fail "the package stage never consulted pacman"
fi

if [[ $out == *"Done."* ]]; then
    pass "the run finishes with Done."
else
    fail "the run did not finish: $(tail -n 3 "$work/run.log" | tr '\n' '; ')"
fi

log_file="$(sed -n 's/.*dry-run log: //p' "$work/run.log" | tail -n 1)"
if [[ -n $log_file && -f $log_file ]] && grep -q '\[dry-run\]' "$log_file"; then
    pass "the dry-run log file was written"
else
    fail "dry-run log missing or empty: '$log_file'"
fi

leaked="$(ls -A "$work/home" 2>/dev/null)"
if [[ -z $leaked ]]; then
    pass "dry-run wrote nothing into the fixture home"
else
    fail "dry-run leaked into the fixture home: $leaked"
fi

if [[ ! -e $work/state ]]; then
    pass "dry-run created no state directory"
else
    fail "dry-run created a state directory: $(find "$work/state" | head -n 5)"
fi

# A full dry run with existing owned folders lists every file it would move
# without rewriting the tree, creating the marker, or touching Hyprland.
owned_home="$work/home/testuser"
mkdir -p "$owned_home/.config/hypr/hyprmod" \
    "$owned_home/.config/waybar" "$owned_home/.config/rofi" \
    "$owned_home/.config/kitty" "$owned_home/.config/matugen/templates"
printf 'user hypr gui\n' >"$owned_home/.config/hypr/hyprland-gui.lua"
printf 'legacy idle\n' >"$owned_home/.config/hypr/hypridle.conf"
printf 'user unknown\n' >"$owned_home/.config/hypr/custom-unknown.txt"
printf 'user waybar notes\n' >"$owned_home/.config/waybar/notes.txt"
ln -s missing-config.conf "$owned_home/.config/rofi/config.conf"
printf 'user kitty extra\n' >"$owned_home/.config/kitty/extra.conf"
printf 'user steam\n' >"$owned_home/.config/matugen/templates/steam.css"
printf 'dead target\n' >"$owned_home/.config/matugen/templates/dead.css"
ln -s missing-template "$owned_home/.config/matugen/templates/dead.css.tmp"
rm -f "$owned_home/.config/matugen/templates/dead.css.tmp"
ln -s missing-template "$owned_home/.config/matugen/templates/dead.css"
: >"$work/hyprctl.log"
tree_before="$(find "$owned_home" -printf '%P %y %l\n' | LC_ALL=C sort)"

install_dry_run_exec "$work" "$ROOT" "$work/state2" HOST_NAME=desktop \
    HYPRLAND_INSTANCE_SIGNATURE=fake >"$work/owned.log" 2>&1
rc=$?
owned_out="$(cat "$work/owned.log")"
tree_after="$(find "$owned_home" -printf '%P %y %l\n' | LC_ALL=C sort)"

if ((rc == 0)) &&
    [[ $owned_out == *"[dry-run] folder hypr: would adopt $owned_home/.config/hypr ->"* &&
        $owned_out == *"[dry-run] folder hypr: backup-only custom-unknown.txt ->"* &&
        $owned_out == *"[dry-run] folder hypr: regenerate hypridle.conf ->"* &&
        $owned_out == *"[dry-run] folder hypr: copy-back hyprland-gui.lua ->"* &&
        $owned_out == *"[dry-run] folder waybar: backup-only notes.txt ->"* &&
        $owned_out == *"[dry-run] folder rofi: backup-only config.conf ->"* &&
        $owned_out == *"[dry-run] folder kitty: backup-only extra.conf ->"* &&
        $owned_out == *"[dry-run] folder matugen: copy-back templates/steam.css ->"* &&
        $owned_out == *"[dry-run] folder matugen: backup-only templates/dead.css ->"* ]]; then
    pass "dry-run lists every moved folder file with its category and backup path"
else
    fail "dry-run owned-folder listing incomplete (rc=$rc): $(grep 'folder ' "$work/owned.log" | head -12 | tr '\n' '; ')"
fi
if [[ $tree_before == "$tree_after" && ! -e $work/state2 &&
    ! -e $owned_home/.local/state/dill-do-ts/owned-folders.tsv ]] &&
    ! grep -q -e 'eval' -e 'getoption' "$work/hyprctl.log" 2>/dev/null; then
    pass "dry-run leaves owned folders, marker, state, and Hyprland untouched"
else
    fail "dry-run mutated owned folders, marker, state, or Hyprland: $(diff <(printf '%s\n' "$tree_before") <(printf '%s\n' "$tree_after") | head -5)"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
