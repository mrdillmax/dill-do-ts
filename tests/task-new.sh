#!/usr/bin/env bash
# task-new.sh: creating a task file allocates the next free NNN id across
# all status folders and refuses duplicate titles or invalid slugs.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$ROOT/scripts/task-new.sh"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
TASKS="$TMP/.tasks"
mkdir -p "$TASKS"/{todo,doing,unverified,blocked,done}

# Ids scattered across folders: the max (007) wins over folder order.
printf '# Task A\n' >"$TASKS/todo/003-a.md"
printf '# Task B\n' >"$TASKS/unverified/007-b.md"
printf '# Task C\n' >"$TASKS/done/005-c.md"

if out="$("$SCRIPT" new-one --title "New One" --body "- [ ] sub" --root "$TMP")"; then
    pass "create exits 0"
else
    fail "create exited non-zero"
fi

if [[ $out == ".tasks/todo/008-new-one.md" && -f "$TASKS/todo/008-new-one.md" ]]; then
    pass "allocates max+1 across all status folders and prints the path"
else
    fail "wrong path or file: $out"
fi

if [[ "$(head -n1 "$TASKS/todo/008-new-one.md")" == "# New One" ]] \
    && grep -q '^- \[ \] sub$' "$TASKS/todo/008-new-one.md"; then
    pass "heading and body written"
else
    fail "heading or body missing"
fi

# Next call sees the new 008 and allocates 009.
out="$("$SCRIPT" new-two --title "New Two" --root "$TMP")"
if [[ $out == ".tasks/todo/009-new-two.md" ]]; then
    pass "id increments from the newly created file"
else
    fail "wrong id after create: $out"
fi

# Duplicate title (same as an existing file in another folder) is refused.
if "$SCRIPT" dup --title "Task B" --root "$TMP" >/dev/null 2>&1; then
    fail "duplicate title was accepted"
else
    pass "duplicate title refused"
fi
[[ ! -e "$TASKS/todo/010-dup.md" ]] || fail "refused duplicate still wrote a file"

# Invalid slug is refused.
if "$SCRIPT" Bad_Slug --title "Bad" --root "$TMP" >/dev/null 2>&1; then
    fail "invalid slug was accepted"
else
    pass "invalid slug refused"
fi

# --body keeps embedded newlines.
"$SCRIPT" multi --title "Multi Line" --body $'line one\nline two' --root "$TMP" >/dev/null
if grep -qx 'line one' "$TASKS/todo/010-multi.md" \
    && grep -qx 'line two' "$TASKS/todo/010-multi.md"; then
    pass "multiline body written"
else
    fail "multiline body mangled"
fi

printf 'task-new.sh: %d passed, %d failed\n' "$PASS" "$FAIL"
((FAIL == 0))
