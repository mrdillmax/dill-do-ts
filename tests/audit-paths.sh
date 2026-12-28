#!/usr/bin/env bash
# audit's Hardcoded paths check skips the .git file a git worktree writes
# (gitdir: /home/<user>/...), while still failing on real shipped files.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# audit.sh resolves DILL_DO_TS_DIR from its own location, so the test audits a
# copy under $work instead of the live repository.
repo="$work/repo"
mkdir -p "$repo/scripts" "$repo/lib" "$work/bin" "$work/home/.config" "$work/state/dill-do-ts"
cp "$ROOT/scripts/audit.sh" "$ROOT/scripts/check-task-files.sh" "$repo/scripts/"
cp "$ROOT/lib/common.sh" "$ROOT/lib/diag.sh" "$ROOT/lib/kernel.sh" "$ROOT/lib/secrets.sh" \
    "$repo/lib/"
: >"$repo/install.sh"
: >"$repo/Makefile"
: >"$repo/README.md"
: >"$repo/README.uk.md"

# A linked worktree's .git is a file with an absolute gitdir path. It is not
# repository content and must not fail the hardcoded-home scan.
printf 'gitdir: /home/testuser/dill-do-ts/.git/worktrees/task\n' >"$repo/.git"

# Stubs: nothing installed, no live Hyprland, fake passwd entry for real_home.
# shellcheck disable=SC2016 # the stub expands its own $FAKE_HOME at run time
printf '#!/bin/sh\nprintf "user:x:1000:1000::%s:/bin/bash\\n" "$FAKE_HOME"\n' \
    "$work/home" >"$work/bin/getent"
printf '#!/bin/sh\nexit 1\n' >"$work/bin/pacman"
printf '#!/bin/sh\nexit 1\n' >"$work/bin/hyprctl"
chmod +x "$work/bin"/*

run_audit() {
    AI_BOX=0 HOME="$work/home" PATH="$work/bin:$PATH" \
        FAKE_HOME="$work/home" XDG_STATE_HOME="$work/state" \
        bash "$repo/scripts/audit.sh" >"$1" 2>&1
}

# --- worktree .git file is exempt --------------------------------------------
run_audit "$work/out-worktree"
if grep -q 'no hardcoded user home paths' "$work/out-worktree" &&
    ! grep -q 'hardcoded home paths found:' "$work/out-worktree"; then
    pass "a worktree .git file does not fail the hardcoded-path scan"
else
    fail "worktree .git hit: $(grep -n 'home paths' "$work/out-worktree" | tr '\n' '|')"
fi

# --- shipped files still fail -------------------------------------------------
printf 'cd /home/testuser/project\n' >"$repo/lib/leak.sh"
run_audit "$work/out-hit"
hits="$(awk '/hardcoded home paths found:/{f=1;next} f && /^== /{exit} f' \
    "$work/out-hit")"
if grep -qF -- 'lib/leak.sh' <<<"$hits"; then
    pass "a shipped hardcoded-home hit is reported"
else
    fail "shipped hit not reported: $(tr '\n' '|' <<<"$hits")"
fi
if grep -qF -- '.git' <<<"$hits"; then
    fail "worktree .git leaked into the fail list: $(tr '\n' '|' <<<"$hits")"
else
    pass "worktree .git stays out of the fail list"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
