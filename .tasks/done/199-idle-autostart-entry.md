# Idle: drop the redundant autostart entry

**What to build:** the autostart helper no longer offers hypridle as a start
entry — the gated unit is the single path that starts idle at login — while
`idle-tune.sh run` stays available as a manual guard that applies the profile
and ensures the unit is alive. This removes the duplicate startup path that
let autostart and the unit both try to run the daemon. Spec: task 196.

**Blocked by:** 197 (Idle: gated unit and transactional enable/disable) — the
unit must already be the gated startup path before the autostart entry goes.

**Status:** ready-for-agent

- [x] The hypridle entry is removed from the autostart defaults and from any
      existing autostart state file, so the autostart menu no longer lists it.
- [x] `idle-tune.sh run` still applies the profile and ensures the unit is
      enabled/started, usable as a manual guard, but is no longer auto-started.
- [x] No path starts a second hypridle copy next to the unit.
- [x] Covered by the autostart and idle tests; `make lint` and the matching
      tests pass; one mutation check recorded in notes.

---
date: 2026-12-28
commit: `cefc45b`
files: `modules/autostart/.local/bin/autostart.sh modules/idle/.local/bin/idle-tune.sh tests/autostart.sh tests/idle.sh docs/agents/tool-docs/INVENTORY.md docs/agents/tool-docs/uwsm.md docs/agents/tool-docs/hypridle.md`
check: 1. After ./install.sh and a re-login (or 'autostart.sh run'), 'autostart.sh list' and the pick menu no longer show hypridle; an existing ~/.local/state/dotfiles/autostart.tsv loses its hypridle row on that run. 2. 'idle-tune.sh --help' describes run as a manual guard; 'idle-tune.sh run' still applies the profile and ensures hypridle.service is alive (enable --now if disabled, start otherwise), and is a no-op while the idle-disabled marker is present. 3. hypridle runs only via the gated unit: no second copy appears in 'pgrep -x hypridle' after login.
done: hypridle is gone from autostart list/pick and migrates out of existing state; idle-tune run acts as manual guard; only the gated unit runs hypridle.
notes: Baseline green before edit: make check all targets ok (lint/test/audit/doctor; sandbox warnings only). Implemented: autostart.sh drops the hypridle DEFAULTS entry and migrate_entries now removes a hypridle row from existing state files (kept-array rebuild, shared by run_entries and pick_entries); idle-tune.sh usage run line reworded to manual guard, run_autostart renamed run_manual_guard; tool-docs INVENTORY/uwsm/hypridle updated. Tests: new tests/autostart.sh (defaults+reset/list hide hypridle; run migrates an existing entry and launches nothing; run+pick share migrate_entries), tests/idle.sh gains a no-idle-tune-reference check. make lint ok; tests/run.sh autostart idle greeter waybar-monitor hypr-load-order style: 206 passed; make check all targets passed.
  Diff reviewed inline: migrate_entries keeps-array rebuild is safe under set -u (bash 5.x, empty-array expansion OK); all-entries-dropped edge leaves a header-only state file, run_entries then reports 'no autostart entries'. Awaiting Check-subagent mutation report.
  Mutation check (Check subagent): deleted the hypridle skip line from migrate_entries — bash -n ok; tests/autostart.sh RED 'FAIL hypridle survived the migration' (+2 related FAILs); restored byte-identical (diff empty, trailing newline), GREEN 5 passed 0 failed.
  Code-review both axes (working tree vs HEAD). Standards: no hard violations; findings acted on — vacuous IDLETUNE_LOG assertion removed (uwsm stub never execs), launch race fixed (fixture drops the host-available waybar row; bounded 2s settle wait before the absence check), structural grep check replaced by a behavioral pick test (pick migrates before the menu, stdin closed). Spec: no missing requirements, no scope creep; noted CLI gap — plain list/status on a stale state file still show the hypridle row until the first login run (pick/run migrate; acceptance targets the menu, met). Checklist ticked. Re-running the mutation check on the rewritten test.
  Mutation re-check on the rewritten test (Check subagent): deleted the hypridle skip line — RED with 'FAIL hypridle survived the migration', 'FAIL run launched the hypridle entry after migrating', 'FAIL pick left hypridle in the state file'; restored byte-identical, GREEN 5 passed 0 failed.
