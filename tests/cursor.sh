#!/usr/bin/env bash
# Cursor live apply: hyprctl setcursor prints a bare "ok"; the installer must
# suppress that and report a labelled result or a useful failure warning.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

if ! command -v script >/dev/null 2>&1; then
    pass "script not installed; skipping live cursor tty test"
    exit 0
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/home" "$work/backup" "$work/state"
cat >"$work/bin/hyprctl" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$FAKE_ROOT/hyprctl.log"
if [[ ${FAIL_HYPRCTL:-0} == 1 ]]; then
    printf 'no wayland socket\n' >&2
    exit 1
fi
printf 'ok\n'
STUB
chmod +x "$work/bin/hyprctl"

cat >"$work/run-cursor.sh" <<'RUNNER'
#!/usr/bin/env bash
# shellcheck source=/dev/null
source "$DILL_DO_TS_DIR/lib/common.sh"
# shellcheck source=/dev/null
source "$DILL_DO_TS_DIR/lib/cursor.sh"
tui_confirm() { printf 'confirm|%s\n' "$*" >>"$FAKE_ROOT/tui.log"; return 0; }
cursor_apply_live demo 24
RUNNER
chmod +x "$work/run-cursor.sh"

run_cursor() {
    # The interactive branch needs a terminal on stdin, so run it under a pty.
    env -i \
        PATH="$work/bin:/usr/bin:/bin" \
        HOME="$work/home" REAL_HOME="$work/home" \
        DILL_DO_TS_DIR="$ROOT" BACKUP_DIR="$work/backup" \
        STATE_DIR="$work/state" FAKE_ROOT="$work" \
        HYPRLAND_INSTANCE_SIGNATURE=test WAYLAND_DISPLAY=wayland-1 \
        DRY_RUN=0 ASSUME_YES=0 VERBOSE=0 \
        FAIL_HYPRCTL="${FAIL_HYPRCTL:-0}" \
        script -qec "$work/run-cursor.sh" /dev/null
}

: >"$work/hyprctl.log"
out="$(run_cursor 2>&1 | tr -d '\r' | sed -E $'s/\x1b\\[[0-9;]*[mK]//g')"
rc=$?
if ((rc == 0)) &&
    ! grep -qx 'ok' <<<"$out" &&
    grep -qx 'ok cursor theme applied live: demo (size 24)' <<<"$out" &&
    grep -qx 'setcursor demo 24' "$work/hyprctl.log"; then
    pass "live cursor apply replaces bare hyprctl ok with a labelled result"
else
    fail "live cursor apply: rc=$rc out=[$out] calls=$(tr '\n' ';' <"$work/hyprctl.log")"
fi

: >"$work/hyprctl.log"
FAIL_HYPRCTL=1 out="$(run_cursor 2>&1 | tr -d '\r' | sed -E $'s/\x1b\\[[0-9;]*[mK]//g')"
rc=$?
if ((rc == 0)) &&
    ! grep -qx 'ok' <<<"$out" &&
    grep -q 'Warning\|warning' <<<"$out" &&
    grep -q 'could not apply cursor theme live' <<<"$out" &&
    grep -q 'no wayland socket' <<<"$out"; then
    pass "live cursor apply failure warns and keeps the install going"
else
    fail "live cursor failure: rc=$rc out=[$out]"
fi

printf '%d passed, %d failed\n' "$PASS" "$FAIL"
((FAIL == 0))
