#!/usr/bin/env bash
# The autostart helper must not offer hypridle: the gated systemd unit is the
# single path that starts idle at login (task 199), and the entry would start
# a second copy next to it.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$ROOT/modules/autostart/.local/bin/dill-do-ts/autostart.sh"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/home" "$work/config" "$work/state" "$work/run"

# Stub the launch wrapper so a started entry is observable in UWSM_LOG. The
# idle-tune.sh stub only makes the hypridle entry command-available; the uwsm
# wrapper never execs it, so the log of the launch path is UWSM_LOG alone.
cat >"$work/bin/uwsm" <<'UWSM'
#!/bin/sh
printf '%s\n' "$*" >>"$UWSM_LOG"
UWSM
printf '#!/bin/sh\nexit 0\n' >"$work/bin/idle-tune.sh"
chmod +x "$work/bin/uwsm" "$work/bin/idle-tune.sh"

export PATH="$work/bin:/usr/bin:/bin"
export HOME="$work/home"
export XDG_CONFIG_HOME="$work/config"
export XDG_STATE_HOME="$work/state"
export XDG_RUNTIME_DIR="$work/run"
export UWSM_LOG="$work/uwsm.log"

STATE="$XDG_STATE_HOME/dill-do-ts/autostart.tsv"

# --- defaults -----------------------------------------------------------------

# The built-in list must not carry a hypridle entry: reset seeds the state
# file from it.
out="$("$SCRIPT" reset 2>&1)"
if [[ ! -e $STATE ]] || ! grep -q hypridle "$STATE"; then
    pass "the default list carries no hypridle entry"
else
    fail "default list still offers hypridle: $(cat "$STATE")"
fi

# list reads the seeded defaults (or the state file); hypridle stays hidden.
out="$("$SCRIPT" list 2>&1)"
if [[ $out != *hypridle* ]]; then
    pass "list hides hypridle"
else
    fail "list shows hypridle: $out"
fi

# --- migration -----------------------------------------------------------------

# A state file written before the change still carries the entry; run must
# drop it (migrate_entries) before the launch loop. The fixture keeps the
# entry launchable (the idle-tune stub is on PATH) and no other entry does,
# so any launch in UWSM_LOG means the migration failed.
printf '1\thypridle\tuwsm app -- idle-tune.sh run\n0\tvesktop\tuwsm app -- vesktop\n' >"$STATE"
rm -f "$UWSM_LOG"
"$SCRIPT" run >/dev/null 2>&1
if [[ -e $STATE ]] && ! grep -q hypridle "$STATE"; then
    pass "run migrates an existing hypridle entry out of the state file"
else
    fail "hypridle survived the migration: state=$(cat "$STATE" 2>/dev/null)"
fi

# The launch happens in the background (setsid ... &): give it a bounded
# moment to write UWSM_LOG before declaring nothing started, or the absence
# check would race the write.
launched=0
for _ in {1..40}; do
    grep -q idle-tune "$UWSM_LOG" 2>/dev/null && { launched=1; break; }
    sleep 0.05
done
if ((launched == 0)); then
    pass "nothing launched after the migration"
else
    fail "run launched the hypridle entry after migrating: $(cat "$UWSM_LOG")"
fi

# --- pick menu -----------------------------------------------------------------

# pick_entries migrates before it builds the menu, so a stale state file
# loses the hypridle row even when the picker itself cannot start (no tty,
# no picker backend): the migration must have landed by then.
printf '1\thypridle\tuwsm app -- idle-tune.sh run\n' >"$STATE"
"$SCRIPT" pick </dev/null >/dev/null 2>&1
if [[ -e $STATE ]] && ! grep -q hypridle "$STATE"; then
    pass "pick migrates the hypridle entry out of the state file"
else
    fail "pick left hypridle in the state file: $(cat "$STATE" 2>/dev/null)"
fi

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
((FAIL == 0)) || exit 1
