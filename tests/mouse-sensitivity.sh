#!/usr/bin/env bash
# Mouse tuner behavior: reading live option values and managed-block saves.
# The regression this guards against: `hyprctl getoption` answers two lines
# ("int: N" then "set: ..."; Hyprland 0.57 src/ipc/s1/Commands.cpp), so the
# value is the FIRST line and the tuner must not read the "set:" metadata
# line. The save checks guard the other regression: save_state used to
# regenerate the whole hosts/<host>/input.lua, wiping hand-written gestures;
# it must now keep everything outside the managed block.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TUNE="$ROOT/modules/mouse-sensitivity/.local/bin/dill-do-ts/mouse-tune.sh"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

stub="$(mktemp -d)"
trap 'rm -rf "$stub"' EXIT
export HOME="$stub/home"
export XDG_CONFIG_HOME="$HOME/.config"
export XDG_STATE_HOME="$stub/state"
export XDG_DATA_HOME="$stub/data"
export XDG_CACHE_HOME="$stub/cache"
mkdir -p "$HOME/.config/hypr"

# hyprctl stub answering in the real two-line format for every option type.
cat >"$stub/hyprctl" <<'EOF'
#!/bin/sh
case "$1" in
    version) printf 'Hyprland 0.57.2\n' ;;
    getoption)
        case "$2" in
            input:follow_mouse)   printf 'int: 2\nset: false\n' ;;
            input:sensitivity)    printf 'float: -0.30\nset: true\n' ;;
            input:accel_profile)  printf 'str: flat\nset: true\n' ;;
            input:force_no_accel) printf 'bool: false\nset: true\n' ;;
            input:scroll_factor)  printf 'float: 1.00\nset: true\n' ;;
            input:touchpad:*)     printf 'bool: true\nset: true\n' ;;
            *) printf 'no such option\n' ;;
        esac
        ;;
    devices)
        if [ -n "${TUNE_STUB_DEVICES:-}" ]; then
            printf '{"mice": [{"name": "%s"}], "touch": []}\n' "$TUNE_STUB_DEVICES"
        else
            printf '{"mice": [], "touch": []}\n'
        fi
        ;;
esac
exit 0
EOF
chmod +x "$stub/hyprctl"

PATH="$stub:$PATH"
if "$TUNE" --show >/dev/null 2>"$stub/err"; then
    fail "removed --show flag was accepted"
else
    pass "removed --show flag is rejected"
fi
if "$TUNE" --repo "$stub" >/dev/null 2>"$stub/err"; then
    fail "removed --repo flag was accepted"
else
    pass "removed --repo flag is rejected"
fi

# --- managed-block save -------------------------------------------------------

# save_state keeps hand-written content outside the managed block and rewrites
# only the block itself. The script is sourceable (its program-only main
# guard), so these checks call save_state directly against a stubbed session.

set --
# shellcheck source=/dev/null
source "$TUNE"
# Sourcing runs the tuner's `set -euo pipefail`; the checks below compare exit
# codes, so drop the fatal mode this test never asked for.
set +e

repo="$stub/repo"
mkdir -p "$repo/hosts/laptop" "$repo/modules" "$repo/lib"
cp "$ROOT/lib/override.sh" "$repo/lib/override.sh"
export DILL_DO_TS_DIR="$repo"
git -C "$repo" init -q
printf '%s\n' '-- Base laptop input.' 'hl.config({ input = { sensitivity = 0.0 } })' \
    >"$repo/hosts/laptop/input.lua"
git -C "$repo" add hosts/laptop/input.lua lib/override.sh
git -C "$repo" -c user.email=test@example.invalid -c user.name=test commit -qm base

# Tuner state, normally initialised by the program's main section. The sourced
# save_state and render_state read these globals; export follows the
# tests/services.sh pattern and tells shellcheck they are read outside.
export HOST=laptop SHOW_TOUCHPAD=1 SENS=-0.45 FM=2 ACCEL='' FNA=false SCROLL=1.00 \
    TP_NAT=true TP_TAP=true TP_DWT=true GSWIPE=true GFINGERS=3 GDISTANCE=300 \
    GCANCEL=0.5 GMINSPEED=5 GESTURES_DIRTY=0
# shellcheck disable=SC2034 # read by the sourced devices_with_settings
declare -A DEV_SENS=() DEV_ACCEL=() DEV_SCROLL=()

target="$repo/hosts/laptop/input.lua"

# Stubs for the tuner's prompts: TUNE_CHOICE feeds choose(); TUNE_QUEUE_FILE
# holds one answer per line for the looping menus (device_menu). The menus
# call choose() inside command substitutions, so the queue lives in a file:
# an in-memory queue would never drain because the pop dies with the
# subshell. A save never reaches choose() when the target carries well-formed
# markers, so an empty TUNE_CHOICE makes the stub fail and the check red
# instead of hanging.
TUNE_CHOICE=""
TUNE_QUEUE_FILE=""
# shellcheck disable=SC2329
choose() {
    if [[ -n $TUNE_QUEUE_FILE && -f $TUNE_QUEUE_FILE ]]; then
        local first
        first="$(sed -n '1p' "$TUNE_QUEUE_FILE")"
        [[ -n $first ]] || return 1
        sed -i '1d' "$TUNE_QUEUE_FILE"
        printf '%s\n' "$first"
        return 0
    fi
    [[ -n $TUNE_CHOICE ]] || return 1
    printf '%s\n' "$TUNE_CHOICE"
}
# shellcheck disable=SC2329
confirm() {
    printf '%s\n' "$1" >>"$stub/prompts"
    if [[ ${REFUSE_MIGRATE:-0} == 1 && $1 == *"Move uncommitted changes"* ]]; then
        return 1
    fi
    if [[ ${REFUSE_WRITE:-0} == 1 && $1 == *"Write this configuration"* ]]; then
        return 1
    fi
    return 0
}

saved="$XDG_STATE_HOME/dill-do-ts/overrides/input.lua"
live="$HOME/.config/hypr/input.lua"
reset_override() { rm -rf "$XDG_STATE_HOME/dill-do-ts"; }
reset_base() { git -C "$repo" checkout -q -- hosts/laptop/input.lua; }

# Answers for the looping menus (device_menu), one per line.
queue_answers() {
    TUNE_QUEUE_FILE="$stub/queue-file"
    printf '%s\n' "$@" >"$TUNE_QUEUE_FILE"
}

# Everything before the managed block, and the block itself. Marker matching
# mirrors replace_managed_block: the full line, no indentation.
outside_of() {
    awk -v b="$MANAGED_BEGIN" '$0 == b { exit } { print }' "$1"
}
block_of() {
    awk -v b="$MANAGED_BEGIN" -v e="$MANAGED_END" '
        $0 == b { inb = 1 }
        inb { print }
        $0 == e { inb = 0 }
    ' "$1"
}
# Lua validity rides along with the save checks. luac is an optional
# interpreter (tests/AGENTS.md): when it is missing, the compile step is
# skipped and the behaviour checks still pass.
lua_ok() {
    command -v luac >/dev/null 2>&1 || return 0
    luac -p "$1" 2>/dev/null
}

write_unmanaged() {
    printf '%s\n' '-- Hand-written gestures, no tuner block.' \
        'local terminal = "kitty"' '' \
        'hl.gesture({' '    fingers = 3,' '    direction = "horizontal",' \
        '    action = "workspace",' '})' >"$target"
}

# First save on a file without markers: keeping appends the block and keeps
# the hand-written content above it; the override holds the merge, live gets
# the published copy and the dirty repository base is migrated and restored.
reset_override
write_unmanaged
TUNE_CHOICE="Keep it and append the tuner block (default)"
( save_state ) >"$stub/keep-out" 2>&1
rc=$?
if ((rc == 0)) && grep -qxF 'local terminal = "kitty"' "$saved" &&
    grep -qF -- "$MANAGED_BEGIN" "$saved" &&
    grep -qF 'sensitivity = -0.45' "$saved" &&
    lua_ok "$saved" &&
    cmp -s -- "$saved" "$live" &&
    [[ $(git -C "$repo" status --porcelain) == "" ]]; then
    pass "unmanaged file: keep stores the merge as an override, publishes it and cleans the repo"
else
    fail "keep save: rc=$rc out=$(tail -n1 "$stub/keep-out" 2>/dev/null) file=$(cat "$saved" 2>/dev/null) repo=$(git -C "$repo" status --porcelain)"
fi
term_line="$(grep -nxF 'local terminal = "kitty"' "$saved" | cut -d: -f1)"
begin_line="$(grep -nF -- "$MANAGED_BEGIN" "$saved" | cut -d: -f1 | head -1)"
if [[ $term_line =~ ^[0-9]+$ && $begin_line =~ ^[0-9]+$ ]] && ((term_line < begin_line)); then
    pass "keep save: hand-written content stays above the managed block"
else
    fail "keep save: layout terminal=$term_line begin=$begin_line"
fi

# Replacing is the explicit drop: the hand-written content is gone.
reset_override
write_unmanaged
TUNE_CHOICE="Replace the whole file (hand-written content is lost)"
( save_state ) >"$stub/replace-out" 2>&1
rc=$?
if ((rc == 0)) && ! grep -qxF 'local terminal = "kitty"' "$saved" &&
    grep -qF -- "$MANAGED_BEGIN" "$saved" &&
    grep -qF 'sensitivity = -0.45' "$saved" &&
    lua_ok "$saved" &&
    cmp -s -- "$saved" "$live"; then
    pass "unmanaged file: replace drops the hand-written content"
else
    fail "replace save: rc=$rc file=$(cat "$saved" 2>/dev/null)"
fi

# A shipped, migrated file (a copy of the real laptop input.lua): an untouched
# save keeps the hand-written part byte-identical, updates the block and does
# not write gesture keys.
TUNE_CHOICE=""
reset_override
cp -- "$ROOT/hosts/laptop/input.lua" "$target"
before_outside="$(outside_of "$target")"
( save_state ) >"$stub/merge-out" 2>&1
rc=$?
block="$(block_of "$saved")"
if ((rc == 0)) && [[ $(outside_of "$saved") == "$before_outside" ]] &&
    grep -qF 'sensitivity = -0.45' "$saved" && ! grep -qF 'sensitivity = 0.0' "$saved" &&
    ! grep -q 'workspace_swipe' <<<"$block" &&
    grep -qF 'workspace_swipe_distance = 300' "$saved" &&
    lua_ok "$saved"; then
    pass "migrated file: merge keeps the hand-written part byte-identical and skips gesture keys"
else
    fail "merge save: rc=$rc block=[$block]"
fi

# Touching the gesture menu marks the gesture keys for the block.
GESTURES_DIRTY=1
( save_state ) >"$stub/dirty-out" 2>&1
rc=$?
block="$(block_of "$saved")"
if ((rc == 0)) && [[ $(outside_of "$saved") == "$before_outside" ]] &&
    grep -qF 'workspace_swipe = true' <<<"$block" &&
    grep -qF 'workspace_swipe_distance = 300' <<<"$block" &&
    lua_ok "$saved"; then
    pass "managed file: GESTURES_DIRTY writes the gesture keys into the block"
else
    fail "dirty gestures save: rc=$rc block=[$block]"
fi
GESTURES_DIRTY=0

# --- per-device overrides across sessions -------------------------------------

# render_state emits hl.device blocks only for devices in the DEV_* arrays,
# and every save regenerates the whole managed block, so a save that never
# opens the device menu used to drop the blocks an earlier session saved.
# seed_device_overrides carries them from the saved block at startup; "Reset
# this device" still unsets them, so the next save drops them.

# A file from an earlier session: a hand-written hl.device outside the managed
# block (preserved verbatim, must not be seeded into the block) and two device
# blocks inside it, in the format render_state writes.
reset_override
cat >"$target" <<EOF
-- Hand-written device, outside the managed block.
hl.device({ name = "Outside Mouse" })
$MANAGED_BEGIN
-- Generated by mouse-tune.sh on 2026-01-01 00:00:00.

hl.device({
    name = "Test Mouse",
    sensitivity = -0.30,
    accel_profile = "flat",
    scroll_factor = 1.50,
})

hl.device({
    name = "Odd \\"Quote\\" Mouse",
    scroll_factor = 2.00,
})
$MANAGED_END
EOF

# A fresh session starts with empty arrays; the seed reads the saved block.
DEV_SENS=()
DEV_ACCEL=()
DEV_SCROLL=()
seed_device_overrides

# The quoted device name needs a quoted subscript: an unquoted one loses its
# quotes to expansion and looks up the wrong key.
if [[ ${DEV_SENS[Test Mouse]:-} == -0.30 && ${DEV_ACCEL[Test Mouse]:-} == flat &&
    ${DEV_SCROLL[Test Mouse]:-} == 1.50 && ${DEV_SCROLL["Odd \"Quote\" Mouse"]:-} == 2.00 ]]; then
    pass "seed: the saved hl.device blocks populate the DEV_* arrays"
else
    fail "seed: sens=[${DEV_SENS[Test Mouse]:-}] accel=[${DEV_ACCEL[Test Mouse]:-}] scroll=[${DEV_SCROLL[Test Mouse]:-}] odd=[${DEV_SCROLL["Odd \"Quote\" Mouse"]:-}]"
fi
if [[ -z ${DEV_SENS[Outside Mouse]:-} && -z ${DEV_ACCEL[Outside Mouse]:-} && -z ${DEV_SCROLL[Outside Mouse]:-} ]]; then
    pass "seed: hand-written hl.device outside the block is not seeded"
else
    fail "seed: the outside device leaked into the arrays"
fi

# An untouched save keeps both blocks, re-escapes the quoted name and leaves
# the hand-written line above the block alone.
( save_state ) >"$stub/dev-keep-out" 2>&1
rc=$?
block="$(block_of "$saved")"
if ((rc == 0)) && grep -qF 'name = "Test Mouse",' <<<"$block" &&
    grep -qF 'sensitivity = -0.30,' <<<"$block" &&
    grep -qF 'accel_profile = "flat",' <<<"$block" &&
    grep -qF 'scroll_factor = 1.50,' <<<"$block" &&
    grep -qF 'name = "Odd \"Quote\" Mouse",' <<<"$block" &&
    ! grep -qF 'Outside Mouse' <<<"$block" &&
    grep -qxF 'hl.device({ name = "Outside Mouse" })' "$saved" &&
    lua_ok "$saved"; then
    pass "untouched save: the seeded hl.device blocks survive, the hand-written one stays outside"
else
    fail "untouched save: rc=$rc block=[$block]"
fi

# The device menu itself: entering it without changing anything keeps the
# blocks, and "Reset this device" drops exactly that device's block. Both
# need pointer_devices, which parses the device list with jq.
if command -v jq >/dev/null 2>&1; then
    export TUNE_STUB_DEVICES="Test Mouse"

    DEV_SENS=()
    DEV_ACCEL=()
    DEV_SCROLL=()
    seed_device_overrides
    queue_answers "Test Mouse" "Back"
    device_menu >"$stub/dev-menu-untouched-out" 2>&1
    ( save_state ) >"$stub/dev-menu-keep-out" 2>&1
    rc=$?
    block="$(block_of "$saved")"
    if ((rc == 0)) && grep -qF 'name = "Test Mouse",' <<<"$block" &&
        grep -qF 'sensitivity = -0.30,' <<<"$block" &&
        grep -qF 'scroll_factor = 1.50,' <<<"$block" &&
        grep -qF 'name = "Odd \"Quote\" Mouse",' <<<"$block" &&
        lua_ok "$saved"; then
        pass "device menu untouched: the seeded hl.device blocks survive the save"
    else
        fail "device menu untouched: rc=$rc block=[$block]"
    fi

    DEV_SENS=()
    DEV_ACCEL=()
    DEV_SCROLL=()
    seed_device_overrides
    queue_answers "Test Mouse" "Reset this device" "Back"
    device_menu >"$stub/dev-menu-reset-out" 2>&1
    ( save_state ) >"$stub/dev-menu-reset-save-out" 2>&1
    rc=$?
    block="$(block_of "$saved")"
    if ((rc == 0)) && grep -qF 'reset overrides for Test Mouse' "$stub/dev-menu-reset-out" &&
        ! grep -qF 'Test Mouse' <<<"$block" &&
        grep -qF 'name = "Odd \"Quote\" Mouse",' <<<"$block" &&
        lua_ok "$saved"; then
        pass "device reset: the save drops the reset device's block and keeps the others"
    else
        fail "device reset: rc=$rc menu=$(tail -n1 "$stub/dev-menu-reset-out" 2>/dev/null) block=[$block]"
    fi

    unset TUNE_STUB_DEVICES
    TUNE_QUEUE_FILE=""
else
    pass "device menu overrides: skipped (no jq for pointer_devices)"
fi

# "Reset to session defaults" (reset_live) clears every per-device override,
# so the next save drops all hl.device blocks — the goal's other explicit
# reset. The live-apply calls go to the hyprctl stub; reset_live runs in this
# shell because it clears the DEV_* arrays the following save renders from.
reset_override
cat >"$target" <<EOF
$MANAGED_BEGIN
hl.device({
    name = "Test Mouse",
    sensitivity = -0.30,
})
$MANAGED_END
EOF
DEV_SENS=()
DEV_ACCEL=()
DEV_SCROLL=()
seed_device_overrides
export SENS_INIT=-0.30 ACCEL_INIT='' FNA_INIT=false SCROLL_INIT=1.00 FM_INIT=2 \
    TP_NAT_INIT=true TP_TAP_INIT=true TP_DWT_INIT=true
reset_live >"$stub/reset-live-out" 2>&1
rc=$?
block="$(block_of "$target")"
if ((rc == 0)) && ((${#DEV_SENS[@]} == 0 && ${#DEV_ACCEL[@]} == 0 && ${#DEV_SCROLL[@]} == 0)); then
    ( save_state ) >"$stub/reset-live-save-out" 2>&1
    rc=$?
    block="$(block_of "$saved")"
    if ((rc == 0)) && ! grep -qF 'hl.device' <<<"$block" && lua_ok "$saved"; then
        pass "session reset: the save drops every hl.device block"
    else
        fail "session reset save: rc=$rc block=[$block]"
    fi
else
    fail "session reset: rc=$rc out=$(tail -n1 "$stub/reset-live-out" 2>/dev/null)"
fi

# Malformed markers — one without its pair, END before BEGIN, an indented
# BEGIN — the save refuses and leaves the file untouched.
reset_override
printf '%s\n' "$MANAGED_BEGIN" >"$target"
( save_state ) >"$stub/begin-out" 2>&1
rc=$?
begin_untouched=0
[[ $(cat "$target") == "$MANAGED_BEGIN" ]] || begin_untouched=1
printf '%s\n' "$MANAGED_END" >"$target"
( save_state ) >"$stub/end-out" 2>&1
rc2=$?
end_untouched=0
[[ $(cat "$target") == "$MANAGED_END" ]] || end_untouched=1
printf '%s\n%s\n' "$MANAGED_END" "$MANAGED_BEGIN" >"$target"
( save_state ) >"$stub/order-out" 2>&1
rc3=$?
order_untouched=0
[[ $(cat "$target") == "$MANAGED_END"$'\n'"$MANAGED_BEGIN" ]] || order_untouched=1
printf '  %s\n%s\n' "$MANAGED_BEGIN" "$MANAGED_END" >"$target"
( save_state ) >"$stub/indent-out" 2>&1
rc4=$?
indent_untouched=0
[[ $(cat "$target") == "  $MANAGED_BEGIN"$'\n'"$MANAGED_END" ]] || indent_untouched=1
if ((rc != 0)) && ((rc2 != 0)) && ((rc3 != 0)) && ((rc4 != 0)) &&
    ((begin_untouched == 0)) && ((end_untouched == 0)) &&
    ((order_untouched == 0)) && ((indent_untouched == 0)); then
    pass "malformed markers: save refuses and leaves the file alone"
else
    fail "malformed markers: rc=$rc/$rc2/$rc3/$rc4 untouched=$begin_untouched/$end_untouched/$order_untouched/$indent_untouched"
fi

# The repo base restored by reset_base has no managed block; keep-appending
# is the default answer for the new save checks.
TUNE_CHOICE="Keep it and append the tuner block (default)"

# Opening the tuner without saving must not migrate, create an override or
# touch live; startup only reads the winning source.
reset_override
reset_base
printf '%s\n' '-- uncommitted edit' >>"$target"
dirty="$(cat "$target")"
printf 'live stays\n' >"$live"
( seed_device_overrides ) >"$stub/open-no-save-out" 2>&1
if [[ ! -e $saved && $(cat "$target") == "$dirty" &&
    $(cat "$live") == 'live stays' ]] &&
    [[ $(git -C "$repo" status --porcelain) != "" ]]; then
    pass "opening without saving leaves repo, live and overrides untouched"
else
    fail "open without save changed state: saved=$(ls "$saved" 2>/dev/null) base=$(tail -n1 "$target") live=$(cat "$live")"
fi

# Declining migration after the write confirmation writes nothing.
reset_override
reset_base
printf '%s\n' '-- uncommitted edit' >>"$target"
dirty="$(cat "$target")"
printf 'live before refusal\n' >"$live"
: >"$stub/prompts"
out="$( (export REFUSE_MIGRATE=1; save_state) 2>&1 )"
rc=$?
if ((rc != 0)) && [[ ! -e $saved && $(cat "$target") == "$dirty" &&
    $(cat "$live") == 'live before refusal' ]] &&
    [[ $out == *"not migrated"* ]] &&
    grep -q 'Move uncommitted changes' "$stub/prompts"; then
    pass "declined migration aborts save and leaves override, repo and live untouched"
else
    fail "declined migration wrote state (rc=$rc): out=$(tail -n1 <<<"$out") saved=$(ls "$saved" 2>/dev/null) live=$(cat "$live")"
fi

# A failed publish reports that the override was updated while live was not,
# and does not offer a reload. A directory at live makes the atomic rename
# fail after the override write succeeded.
reset_override
reset_base
rm -rf "$HOME/.dill-do-ts-backup"
rm -f -- "$live"
mkdir -p -- "$live"
printf 'keep\n' >"$live/sentinel"
: >"$stub/prompts"
out="$( save_state 2>&1 )"
rc=$?
if ((rc != 0)) && [[ -f $saved ]] &&
    grep -qF -- "$MANAGED_BEGIN" "$saved" &&
    [[ -d $live && $(cat "$live/sentinel") == keep ]] &&
    [[ $out == *"updated, but publishing"* ]] &&
    ! grep -q 'Reload Hyprland' "$stub/prompts"; then
    pass "failed publish keeps live, reports the override update and skips reload"
else
    fail "failed publish handling wrong (rc=$rc): out=$(tail -n2 <<<"$out") live=$(ls -ld "$live") prompts=$(cat "$stub/prompts")"
fi
rm -rf -- "$live"

# A differing live copy is backed up and warned about before publish replaces it.
reset_override
reset_base
printf 'manual live edit\n' >"$live"
rm -rf "$HOME/.dill-do-ts-backup"
out="$( save_state 2>&1 )"
rc=$?
backup_hits="$(grep -rlF 'manual live edit' "$HOME/.dill-do-ts-backup" 2>/dev/null | wc -l)"
if ((rc == 0)) && ((backup_hits > 0)) &&
    [[ $out == *"differs from the saved configuration; backup:"* ]] &&
    cmp -s -- "$saved" "$live"; then
    pass "differing live copy is backed up, warned about and then replaced"
else
    fail "live backup handling wrong (rc=$rc, hits=$backup_hits, out=$(tail -n1 <<<"$out"), live=$(cat "$live"))"
fi

# If backing up a differing live copy fails, the override update is reported
# and live is left untouched (no publish).
reset_override
reset_base
rm -rf "$HOME/.dill-do-ts-backup"
: >"$stub/prompts"
printf 'live before backup failure\n' >"$live"
out="$(
    # shellcheck disable=SC2329 # called indirectly by save_state
    backup_file() {
        [[ $2 == config/hypr/input.lua ]] && return 1
        printf 'stub backup\n'
    }
    save_state 2>&1
)"
rc=$?
if ((rc != 0)) && [[ -f $saved ]] && grep -qF -- "$MANAGED_BEGIN" "$saved" &&
    [[ $(cat "$live") == 'live before backup failure' ]] &&
    [[ $out == *"updated, but backing up"* ]] &&
    ! grep -q 'Reload Hyprland' "$stub/prompts"; then
    pass "failed live backup keeps live, reports the override update and skips publish"
else
    fail "failed live backup handling wrong (rc=$rc): out=$(tail -n2 <<<"$out") live=$(cat "$live")"
fi

# backup_file must report a failed mkdir/copy instead of returning the path
# (save_state relies on the status to abort before overwriting anything).
rm -rf "$HOME/.dill-do-ts-backup"
: >"$HOME/.dill-do-ts-backup"
if ! backup_file "$target" "config/hypr/input.lua" >/dev/null 2>&1; then
    pass "backup_file returns nonzero when the backup directory cannot be created"
else
    fail "backup_file reported success after a failed backup"
fi
rm -f "$HOME/.dill-do-ts-backup"

# HyprMod shadow warning: global input keys in hyprland-gui.lua mask the
# override; the foreign file is never edited.
reset_override
reset_base
rm -rf "$HOME/.dill-do-ts-backup"
gui="$HOME/.config/hypr/hyprland-gui.lua"
printf 'hl.config({ input = { follow_mouse = 2 } })\n' >"$gui"
gui_before="$(cat "$gui")"
out="$( save_state 2>&1 )"
rc=$?
if ((rc == 0)) && [[ $out == *"will be masked"* ]] &&
    [[ $(cat "$gui") == "$gui_before" ]]; then
    pass "shadow check warns for global input keys without editing hyprland-gui.lua"
else
    fail "shadow warning wrong (rc=$rc): out=$(tail -n2 <<<"$out") gui=$(cat "$gui")"
fi
rm -f "$gui"

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
