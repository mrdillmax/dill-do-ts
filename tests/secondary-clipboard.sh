#!/usr/bin/env bash
# The secondary clipboard buffer: copy captures the selection without keeping
# it in the main clipboard (Ctrl+C in apps, primary selection in terminals);
# paste offers the slot as sensitive text (cliphist ignores it), sends Ctrl+V
# through Hyprland's send_shortcut, waits for the app to read it, then restores
# the main clipboard.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HELPER="$ROOT/modules/hypr/.local/bin/dill-do-ts/secondary-clipboard.sh"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/home" "$work/state" "$work/run"

# Stubs log their invocations to one shared file so the test can assert order.
cat >"$work/bin/wl-paste" <<'STUB'
#!/bin/sh
# shellcheck disable=SC2016 # the stub keeps $QUEUE/$CLIP literal for run-time expansion.
printf 'wl-paste %s\n' "$*" >>"$CALLS"
case " $* " in
    *" --list-types "*)
        [ -f "$CLIP_TYPES" ] && cat "$CLIP_TYPES"
        ;;
    *" --primary "*)
        [ -f "$QUEUE" ] && cat "$QUEUE"
        ;;
    *" --type "*)
        [ -f "$CLIP" ] && cat "$CLIP"
        ;;
esac
STUB
cat >"$work/bin/wl-copy" <<'STUB'
#!/bin/sh
# shellcheck disable=SC2016 # the stub keeps $CALLS/etc literal for run-time expansion.
data=''
case " $* " in
    *" --clear "*) ;;
    *) [ -t 0 ] || data="$(cat)" ;;
esac
printf 'wl-copy %s [%s]\n' "$*" "$data" >>"$CALLS"
case " $* " in
    *" --clear "*) : >"$CLIP" ;;
    *) printf '%s' "$data" >"$CLIP" ;;
esac
STUB
cat >"$work/bin/hyprctl" <<'STUB'
#!/bin/sh
# shellcheck disable=SC2016 # the stub keeps $CALLS/etc literal for run-time expansion.
printf 'hyprctl %s\n' "$*" >>"$CALLS"
case "$*" in
    'activewindow -j')
        printf '{"class":"%s"}\n' "$(cat "$APP_CLASS")"
        ;;
    *'key = "c"'*)
        # Simulate the focused app handling Ctrl+C: new clipboard and a new
        # cliphist entry from the watcher.
        if [ -s "$COPY_APP" ]; then
            cat "$COPY_APP" >"$CLIP"
            printf 'text/plain;charset=utf-8\n' >"$CLIP_TYPES"
            id="$(cat "$NEXTID")"
            printf '%s' "$((id + 1))" >"$NEXTID"
            preview="$(tr '\n\t' '  ' <"$CLIP")"
            {
                printf '%s\t%s\n' "$id" "$preview"
                [ -f "$DB" ] && cat "$DB"
            } >"$DB.tmp"
            mv "$DB.tmp" "$DB"
        fi
        ;;
esac
STUB
cat >"$work/bin/cliphist" <<'STUB'
#!/bin/sh
# shellcheck disable=SC2016 # the stub keeps $CALLS/$DB literal for run-time expansion.
case "$1" in
    list)
        printf 'cliphist list\n' >>"$CALLS"
        [ -f "$DB" ] && cat "$DB"
        ;;
    delete)
        id="$(head -n 1)"
        printf 'cliphist delete [%s]\n' "$id" >>"$CALLS"
        if [ -n "$id" ] && [ -f "$DB" ]; then
            awk -F'\t' -v id="$id" '$1 != id' "$DB" >"$DB.tmp"
            mv "$DB.tmp" "$DB"
        fi
        ;;
esac
STUB
cat >"$work/bin/jq" <<'STUB'
#!/bin/sh
# Minimal jq stub for the script's `.class` query.
[ -t 0 ] || sed -n 's/.*"class":"\([^"]*\)".*/\1/p'
STUB
cat >"$work/bin/flock" <<'STUB'
#!/bin/sh
# shellcheck disable=SC2016 # the stub keeps $CALLS literal for run-time expansion.
printf 'flock %s\n' "$*" >>"$CALLS"
[ -e "$FLOCK_BUSY" ] && exit 1
exit 0
STUB
cat >"$work/bin/sleep" <<'STUB'
#!/bin/sh
# shellcheck disable=SC2016 # the stub keeps $CALLS literal for run-time expansion.
printf 'sleep %s\n' "$*" >>"$CALLS"
STUB
# wtype must never be called: key injection is Hyprland's send_shortcut.
cat >"$work/bin/wtype" <<'STUB'
#!/bin/sh
# shellcheck disable=SC2016 # the stub keeps $CALLS literal for run-time expansion.
printf 'wtype %s\n' "$*" >>"$CALLS"
exit 1
STUB
for stub in wl-paste wl-copy hyprctl jq cliphist flock sleep wtype; do
    chmod +x "$work/bin/$stub"
done
export CALLS="$work/calls" QUEUE="$work/queue" CLIP="$work/clip" \
    CLIP_TYPES="$work/clip-types" COPY_APP="$work/copy-app" \
    APP_CLASS="$work/app-class" DB="$work/db" NEXTID="$work/nextid" \
    FLOCK_BUSY="$work/flock-busy"

run() {
    HOME="$work/home" XDG_RUNTIME_DIR="$work/run" STATE_DIR="$work/state" \
        PATH="$work/bin:$PATH" "$HELPER" "$@"
}

slot="$work/state/slot"

# --- copy in a browser/editor: Ctrl+C into the app, restore main clipboard ---
: >"$work/calls"
printf 'old primary' >"$work/queue"
printf 'main clipboard' >"$work/clip"
printf 'image/png\ntext/plain;charset=utf-8\n' >"$work/clip-types"
printf 'selected text' >"$work/copy-app"
printf 'browser' >"$work/app-class"
printf '42\tprevious entry\n' >"$work/db"
printf '43' >"$work/nextid"
rm -f "$FLOCK_BUSY"
run copy
if [[ $(cat "$slot" 2>/dev/null) == 'selected text' ]]; then
    pass "copy stores the app's Ctrl+C selection in the slot file"
else
    fail "copy stored: $(cat "$slot" 2>/dev/null)"
fi
if grep -qx 'hyprctl dispatch hl.dsp.send_shortcut({ mods = "CTRL", key = "c" })' "$work/calls"; then
    pass "copy sends Ctrl+C through Hyprland send_shortcut"
else
    fail "copy Ctrl+C call: $(cat "$work/calls")"
fi
if grep -qx 'wl-copy --sensitive --type text/plain;charset=utf-8 \[main clipboard\]' "$work/calls"; then
    pass "copy restores the main clipboard afterwards"
else
    fail "copy restore call: $(cat "$work/calls")"
fi
if [[ $(cat "$work/clip") == 'main clipboard' ]]; then
    pass "main clipboard content is unchanged after copy"
else
    fail "copy left clipboard as: $(cat "$work/clip" 2>/dev/null)"
fi
if [[ $(cat "$work/db") == $'42\tprevious entry' ]]; then
    pass "copy drops the transient selection from cliphist history"
else
    fail "cliphist history after copy: $(cat "$work/db")"
fi
if ! grep -q '^wtype' "$work/calls"; then
    pass "copy never invokes wtype"
else
    fail "copy called wtype: $(cat "$work/calls")"
fi
readarray -t calls <"$work/calls"
expected=(
    'flock -n 9'
    'wl-paste --list-types'
    'hyprctl activewindow -j'
    'wl-paste --no-newline --type text/plain;charset=utf-8'
    'cliphist list'
    'sleep 0.2'
    'hyprctl dispatch hl.dsp.send_shortcut({ mods = "CTRL", key = "c" })'
    'sleep 0.1'
    'wl-paste --no-newline --type text'
    'cliphist list'
    'cliphist delete [43]'
    'wl-copy --sensitive --type text/plain;charset=utf-8 [main clipboard]'
)
if [[ ${calls[*]} == "${expected[*]}" ]]; then
    pass "copy order: lock -> save -> Ctrl+C -> read -> history cleanup -> restore"
else
    fail "copy order: $(cat "$work/calls")"
fi

# --- copy in a terminal: primary selection, no simulated Ctrl+C (SIGINT) -----
: >"$work/calls"
printf 'terminal selection' >"$work/queue"
printf 'main clipboard' >"$work/clip"
printf 'text/plain;charset=utf-8\n' >"$work/clip-types"
printf 'kitty' >"$work/app-class"
rm -f "$FLOCK_BUSY"
run copy
if [[ $(cat "$slot") == 'terminal selection' ]]; then
    pass "copy in a terminal reads the primary selection"
else
    fail "terminal copy stored: $(cat "$slot")"
fi
if ! grep -q 'key = "c"' "$work/calls" && [[ $(cat "$work/clip") == 'main clipboard' ]]; then
    pass "terminal copy does not send Ctrl+C or touch the main clipboard"
else
    fail "terminal copy calls: $(cat "$work/calls")"
fi

# --- copy with no selection keeps the previous slot --------------------------
printf 'kept slot' >"$slot"
printf 'main clipboard' >"$work/clip"
printf 'text/plain;charset=utf-8\n' >"$work/clip-types"
: >"$work/copy-app"
printf 'browser' >"$work/app-class"
: >"$work/db"
: >"$work/queue"
: >"$work/calls"
rm -f "$FLOCK_BUSY"
run copy
if [[ $(cat "$slot") == 'kept slot' ]]; then
    pass "copy with an empty selection keeps the previous slot"
else
    fail "copy overwrote the slot: $(cat "$slot" 2>/dev/null)"
fi

# --- copy while another copy/paste holds the lock is a no-op -----------------
printf 'held slot' >"$slot"
: >"$work/calls"
: >"$FLOCK_BUSY"
run copy
if [[ $(cat "$work/calls") == 'flock -n 9' ]] && [[ $(cat "$slot") == 'held slot' ]]; then
    pass "copy skips when another operation holds the lock"
else
    fail "busy lock was not respected: $(cat "$work/calls")"
fi
rm -f "$FLOCK_BUSY"

# --- paste: slot as sensitive text, send Ctrl+V, restore main clipboard ------
: >"$work/calls"
printf 'selected text' >"$slot"
printf 'main clipboard' >"$work/clip"
printf 'image/png\ntext/plain;charset=utf-8\n' >"$work/clip-types"
: >"$work/db"
rm -f "$FLOCK_BUSY"
run paste
if grep -qx 'wl-paste --no-newline --type text/plain;charset=utf-8' "$work/calls"; then
    pass "paste saves the text main clipboard first"
else
    fail "paste did not save the main clipboard: $(cat "$work/calls")"
fi
if grep -qx 'wl-copy --sensitive --type text/plain \[selected text\]' "$work/calls"; then
    pass "paste offers the slot as sensitive text (cliphist ignores it)"
else
    fail "paste slot copy: $(cat "$work/calls")"
fi
if grep -qx 'hyprctl dispatch hl.dsp.send_shortcut({ mods = "CTRL", key = "v" })' "$work/calls"; then
    pass "paste sends Ctrl+V through Hyprland send_shortcut"
else
    fail "paste send_shortcut call: $(cat "$work/calls")"
fi
if grep -qx 'wl-copy --sensitive --type text/plain;charset=utf-8 \[main clipboard\]' "$work/calls"; then
    pass "paste restores the main clipboard afterwards"
else
    fail "paste restore call: $(cat "$work/calls")"
fi
if [[ $(cat "$work/clip") == 'main clipboard' ]]; then
    pass "main clipboard content is unchanged after paste"
else
    fail "paste left clipboard as: $(cat "$work/clip" 2>/dev/null)"
fi
if ! grep -q '^wtype\|^cliphist' "$work/calls"; then
    pass "paste never invokes wtype or cliphist"
else
    fail "paste called a removed helper: $(cat "$work/calls")"
fi
readarray -t calls <"$work/calls"
expected=(
    'flock -n 9'
    'wl-paste --list-types'
    'wl-paste --no-newline --type text/plain;charset=utf-8'
    'wl-copy --sensitive --type text/plain [selected text]'
    'sleep 0.2'
    'hyprctl dispatch hl.dsp.send_shortcut({ mods = "CTRL", key = "v" })'
    'sleep 1'
    'wl-copy --sensitive --type text/plain;charset=utf-8 [main clipboard]'
)
if [[ ${calls[*]} == "${expected[*]}" ]]; then
    pass "paste order: lock -> save -> slot -> wait -> Ctrl+V -> wait -> restore"
else
    fail "paste order: $(cat "$work/calls")"
fi

# --- paste while the lock is held is a no-op ---------------------------------
: >"$work/calls"
: >"$FLOCK_BUSY"
run paste
if [[ $(cat "$work/calls") == 'flock -n 9' ]] && [[ $(cat "$work/clip") == 'main clipboard' ]]; then
    pass "paste skips when another operation holds the lock"
else
    fail "paste busy lock was not respected: $(cat "$work/calls")"
fi
rm -f "$FLOCK_BUSY"

# --- paste with empty main clipboard: empty sensitive offer, never --clear ---
: >"$work/calls"
printf 'selected text' >"$slot"
: >"$work/clip"
: >"$work/clip-types"
run paste
if grep -qx 'wl-copy --sensitive --type text/plain \[\]' "$work/calls" &&
    [[ ! -s $work/clip ]] && ! grep -q -- '--clear' "$work/calls"; then
    pass "paste with an empty main clipboard clears it without cliphist clear-state"
else
    fail "empty main clipboard restore: $(cat "$work/calls")"
fi

# --- paste with an empty slot does nothing -----------------------------------
: >"$work/calls"
rm -f "$slot"
run paste
if [[ ! -s $work/calls ]]; then
    pass "paste with an empty slot does nothing"
else
    fail "paste ran with an empty slot: $(cat "$work/calls")"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
