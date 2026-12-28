#!/usr/bin/env bash
# doctor's Waybar staleness check must warn only when waybar started before
# the config's mtime: a stale waybar warns, one started after it or exactly
# at it stays quiet. ps -o etimes= gives the process uptime, stat -c %Y the
# config mtime as epoch seconds, so "started before the change" means
# elapsed > now - modified (strictly: equality means "at the mtime").
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/home/.config/waybar" "$work/repo" \
    "$work/state/dill-do-ts"

# Fixed clock and file times: the config changed 10 minutes before NOW.
NOW=1900000000
MODIFIED=$((NOW - 600))
REAL_DATE="$(command -v date)"
REAL_STAT="$(command -v stat)"

# shellcheck disable=SC2016 # the stubs expand their own variables at run time
printf '#!/bin/sh\nprintf "user:x:1000:1000::%s:/bin/bash\\n"\n' \
    "$work/home" >"$work/bin/getent"
# shellcheck disable=SC2016 # the stub expands $STUB_LOG at run time
printf '#!/bin/sh\necho pgrep >>"$STUB_LOG"\nprintf "4242\\n"\n' \
    >"$work/bin/pgrep"
# shellcheck disable=SC2016 # the stub expands $STUB_LOG and $STUB_ELAPSED at run time
printf '#!/bin/sh\necho ps >>"$STUB_LOG"\nprintf "%%s\\n" "$STUB_ELAPSED"\n' \
    >"$work/bin/ps"
# shellcheck disable=SC2016 # the stub expands $STUB_LOG and $STUB_MODIFIED at run time
printf '#!/bin/sh\nif [ "$1" = "-c" ] && [ "$2" = "%%Y" ]; then\necho stat >>"$STUB_LOG"\nprintf "%%s\\n" "$STUB_MODIFIED"\nelse\nexec %s "$@"\nfi\n' \
    "$REAL_STAT" >"$work/bin/stat"
# shellcheck disable=SC2016 # the stub expands $STUB_NOW at run time
printf '#!/bin/sh\nif [ "$1" = "+%%s" ]; then\nprintf "%%s\\n" "$STUB_NOW"\nelse\nexec %s "$@"\nfi\n' \
    "$REAL_DATE" >"$work/bin/date"
# ramcache status invokes psd preview, which calls pgrep on its own and
# would pollute the stub counts below.
printf '#!/bin/sh\nexit 0\n' >"$work/bin/ramcache"
chmod +x "$work/bin"/*

printf '{}\n' >"$work/home/.config/waybar/config.jsonc"
printf 'repo content\n' >"$work/repo/file.conf"
digest="$(sha256sum "$work/repo/file.conf" | cut -d' ' -f1)"
install -m 0644 "$work/repo/file.conf" "$work/home/managed.conf"
printf 'copy\t%s\t%s\t%s\t-\n' "$work/home/managed.conf" \
    "$work/repo/file.conf" "$digest" >"$work/state/dill-do-ts/managed.tsv"

run_doctor() {
    local elapsed="$1" tag="$2"
    PATH="$work/bin:$PATH" STUB_LOG="$work/stubs.log" STUB_ELAPSED="$elapsed" \
        STUB_MODIFIED="$MODIFIED" STUB_NOW="$NOW" XDG_STATE_HOME="$work/state" \
        bash "$ROOT/scripts/doctor.sh" >"$work/out.$tag" 2>"$work/err.$tag"
}

# Stale: uptime 1200s against a config modified 600s ago means waybar started
# before the change, so the SIGUSR2 warning is due.
run_doctor 1200 stale
if grep -q 'Waybar started before its config changed' "$work/out.stale"; then
    pass "a waybar older than the config mtime warns"
else
    fail "a stale waybar did not warn"
fi

# Fresh: uptime 300s means waybar started after the change; no warning.
run_doctor 300 fresh
if grep -q 'Waybar started before its config changed' "$work/out.fresh"; then
    fail "a fresh waybar warned anyway"
else
    pass "a waybar newer than the config mtime stays quiet"
fi

# Boundary: uptime exactly equal to the seconds-since-change means waybar
# started AT the mtime, not before it; the comparison is strict, so quiet.
run_doctor 600 boundary
if grep -q 'Waybar started before its config changed' "$work/out.boundary"; then
    fail "a waybar started at the mtime warned anyway"
else
    pass "a waybar started exactly at the config mtime stays quiet"
fi

# All three runs must reach the check: per run doctor calls pgrep twice, ps
# once and stat (the %Y branch) once, so the log carries 6/3/3 lines.
counts="$(awk '{print $1}' "$work/stubs.log" 2>/dev/null | sort | uniq -c |
    awk '{printf "%s=%s ", $2, $1}')"
if [[ $counts == *"pgrep=6 "* && $counts == *"ps=3 "* && $counts == *"stat=3 "* ]]; then
    pass "the pgrep, ps and stat stubs ran in every run ($counts)"
else
    fail "the staleness check did not run in all runs: $counts"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
