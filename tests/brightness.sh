#!/usr/bin/env bash
# The backlight helper clamps at 5% and 100%, for keys and the Waybar wheel.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HELPER="$ROOT/modules/hypr/.local/bin/dill-do-ts/brightness-adjust.sh"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/empty"

cat >"$work/bin/brightnessctl" <<'STUB'
#!/bin/sh
case "$1" in
    -m) printf 'intel_backlight,backlight,0,%s%%,1000\n' "${BRIGHT_PERCENT:-10}" ;;
    set) printf '%s\n' "$*" >>"$BRIGHT_CALLS" ;;
esac
STUB
chmod +x "$work/bin/brightnessctl"
cat >"$work/bin/swayosd-client" <<'STUB'
#!/bin/sh
printf '%s\n' "$*" >>"$OSD_CALLS"
STUB
chmod +x "$work/bin/swayosd-client"
export BRIGHT_CALLS="$work/calls" OSD_CALLS="$work/osd-calls"

run() {
    BRIGHT_PERCENT="$1" PATH="$work/bin:$PATH" "$HELPER" "$2" "${@:3}"
}

run 6 down
if grep -qx 'set 5%' "$work/calls"; then
    pass "down from 6% stops at the 5% floor"
else
    fail "down from 6%: $(cat "$work/calls" 2>/dev/null)"
fi

: >"$work/calls"
run 5 down
if grep -qx 'set 5%' "$work/calls"; then
    pass "down from 5% stays at 5%"
else
    fail "down from 5%: $(cat "$work/calls" 2>/dev/null)"
fi

: >"$work/calls"
run 99 up
if grep -qx 'set 100%' "$work/calls"; then
    pass "up from 99% stops at 100%"
else
    fail "up from 99%: $(cat "$work/calls" 2>/dev/null)"
fi

: >"$work/calls"
run 100 up
if grep -qx 'set 100%' "$work/calls"; then
    pass "up from 100% stays at 100%"
else
    fail "up from 100%: $(cat "$work/calls" 2>/dev/null)"
fi

: >"$work/osd-calls"
run 35 up
osd="$(cat "$work/osd-calls" 2>/dev/null)"
if [[ $osd == *'--custom-progress 0.40'* ]]; then
    pass "the OSD sends --custom-progress as a 0.0-1.0 fraction"
else
    fail "OSD call without a fraction: $osd"
fi

if [[ $osd != *'--custom-message'* && $(wc -l <"$work/osd-calls") == 1 ]]; then
    pass "the OSD draws in one action, no message flag"
else
    fail "OSD drew twice or sent a message: $osd"
fi

if PATH="$work/bin:$PATH" "$HELPER" up --osd >/dev/null 2>&1; then
    fail "removed --osd flag was accepted"
else
    pass "removed --osd flag is rejected"
fi
if PATH="$work/bin:$PATH" "$HELPER" up --step=10 >/dev/null 2>&1; then
    fail "removed --step flag was accepted"
else
    pass "removed --step flag is rejected"
fi

rm -f "$work/calls"
PATH="$work/empty" "$(command -v bash)" "$HELPER" down
if [[ ! -e $work/calls ]]; then
    pass "no backlight device is a safe no-op"
else
    fail "the helper wrote without brightnessctl"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
