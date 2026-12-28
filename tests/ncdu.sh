#!/usr/bin/env bash
# ncdu: palette template renders matugen roles and the wrapper remaps ANSI
# slots on a TTY, restores them afterwards, and falls back on non-TTY runs.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WRAPPER="$ROOT/modules/apps/.local/bin/dill-do-ts/ncdu"
TPL="$ROOT/modules/matugen/.config/matugen/templates/ncdu-palette.env"
CONFIG="$ROOT/modules/apps/.config/ncdu/config"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

if grep -q '^--color dark$' "$CONFIG" && grep -q '^--graph-style eighth-block$' "$CONFIG"; then
    pass "ncdu config selects the dark palette and block graphs"
else
    fail "ncdu config misses the palette or graph style"
fi

if grep -qE '#[0-9A-Fa-f]{3,8}\b' "$TPL"; then
    fail "ncdu palette template has a literal hex colour"
else
    pass "ncdu palette template uses palette placeholders only"
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/real" "$work/xdg/ncdu" "$work/wrapper"
# Render distinct placeholder colours so each remapped slot can be asserted.
python3 - "$TPL" "$work/xdg/ncdu/palette.sh" <<'PY'
import re, sys
text = open(sys.argv[1]).read()
roles = {}
def repl(m):
    role = m.group(1)
    roles.setdefault(role, len(roles) + 1)
    return "#%06x" % roles[role]
open(sys.argv[2], "w").write(re.sub(r"\{\{\s*colors\.([a-z0-9_]+)\.default\.hex\s*\}\}", repl, text))
PY
cp "$WRAPPER" "$work/wrapper/ncdu"
chmod +x "$work/wrapper/ncdu"
cat >"$work/real/ncdu" <<'STUB'
#!/bin/sh
printf '%s\n' "$*" >>"$NCDU_TEST_LOG"
printf 'stub-ncdu\n'
exit 7
STUB
chmod +x "$work/real/ncdu"

# Non-TTY: pass through to the real binary without palette escapes.
out="$(env XDG_CONFIG_HOME="$work/xdg" NCDU_TEST_LOG="$work/args" \
    PATH="$work/wrapper:$work/real:/usr/bin:/bin" \
    "$work/wrapper/ncdu" --version 2>&1)"
if [[ $out == "stub-ncdu" && $(cat "$work/args") == "--version" && $out != *$'\033]4;'* ]]; then
    pass "non-TTY ncdu runs the real binary without palette remapping"
else
    fail "non-TTY ncdu did not pass through cleanly: $out"
fi

if ! command -v script >/dev/null 2>&1; then
    pass "script is not installed; PTY palette check skipped"
    printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
    ((FAIL == 0))
    exit
fi

# TTY: remap slots 0-7 to the rendered palette, run ncdu, restore on exit.
# shellcheck disable=SC2016
cmd='XDG_CONFIG_HOME="$1" NCDU_TEST_LOG="$2" PATH="$3:$4:/usr/bin:/bin" "$5" --help; rc=$?; printf "rc=%s\n" "$rc"'
: >"$work/args"
script -qec "bash -c '$cmd' _ '$work/xdg' '$work/args' '$work/wrapper' '$work/real' '$work/wrapper/ncdu'" "$work/typescript" >/dev/null 2>&1
if grep -q 'stub-ncdu' "$work/typescript" && grep -qx -- '--help' "$work/args"; then
    pass "PTY ncdu runs the real binary with its arguments"
else
    fail "PTY ncdu did not run the real binary: $(cat "$work/args" 2>/dev/null)"
fi
if grep -aq $'\033]4;0;#' "$work/typescript" &&
    grep -aq $'\033]4;7;#' "$work/typescript" &&
    grep -aq $'\033]104;0\a' "$work/typescript" &&
    grep -aq $'\033]104;7\a' "$work/typescript"; then
    pass "PTY ncdu remaps all ANSI slots and restores them after exit"
else
    fail "PTY ncdu did not emit the palette remap and restore sequences"
fi
if grep -aq 'rc=7' "$work/typescript"; then
    pass "ncdu exit status passes through the wrapper"
else
    fail "ncdu exit status was not preserved"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
