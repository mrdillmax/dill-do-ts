# Idle: the on/off toggle moves to Menu

**What to build:** the control center grows an Enable/Disable idle row on the
Menu page beside the other frequent toggles, and the Features page no longer
lists it; the row's label reads the same state marker the unit gate uses, so it
can never disagree with what actually runs. The idle timer settings stay in
Configuration -> Idle, unchanged. Spec: task 196.

**Blocked by:** 197 (Idle: gated unit and transactional enable/disable) — the
marker it reads is introduced there.

**Status:** ready-for-agent

- [x] The Menu page lists an Enable/Disable idle row whose label is derived
      from the state marker (absent = "Disable idle", present = "Enable idle").
- [x] The Features page no longer lists idle; it keeps only unit/symlink-driven
      rows.
- [x] Toggling the row flips the marker through `idle-tune.sh` (transactional,
      as in 197) and the loop keeps running so the label refreshes in place.
- [x] The Configuration -> Idle timer page is unchanged.
- [x] Covered by a test with stubbed pick_icon/notify asserting the Menu lists
      the row, Features does not, and the label follows the marker.
- [x] `make lint` and the matching tests pass; one mutation check recorded
      in notes.

---
date: 2026-12-28
commit: `d772f68`
files: `modules/control-center/.local/bin/dotfiles-control-center tests/control-center.sh`
check: 1. After ./install.sh open the control center Menu page: an Enable/Disable idle row appears beside the other quick toggles (it needs idle-tune.sh on PATH). 2. Its label matches reality: with the marker absent ($XDG_STATE_HOME/dotfiles/idle-disabled, default ~/.local/state/dotfiles/idle-disabled) it reads 'Disable idle'; run 'idle-tune.sh disable' — the row flips to 'Enable idle' and a notification says 'Idle disabled'; 'idle-tune.sh enable' flips it back. 3. The Features page no longer lists idle. 4. Configuration -> Idle still lists the timer settings and saves them unchanged.
done: Idle toggle lives on Menu with a marker-driven label and idle-tune toggle; Features no longer lists idle and Configuration -> Idle settings still save.
notes: Baseline: spec 196 (unverified/) approves the design — row moves Features->Menu, label reads the 197 marker (absent=enabled), toggle goes through idle-tune.sh, Configuration->Idle unchanged. Current code: dotfiles-control-center idle_label/idle_toggle read idle.conf ENABLED (stale since 197 dropped ENABLED); Features page lists the row (line 'have idle-tune.sh && specs+=' in features_page); Menu does not. Tests to update: tests/control-center.sh page-split test (~522), features full-row test (~1586), menu toggles test (~1628 negative regex excludes 'idle').
  Implemented: idle_label/idle_toggle now read $STATE_DIR/idle-disabled (marker, task 197) instead of idle.conf ENABLED; idle_toggle calls idle-tune.sh toggle transactionally and reports failure (Idle could not be toggled: ...). Menu page gains the row (have idle-tune.sh gate, icon f011) after the float row; Features row and case removed; stale comments updated (idle_load_state, feature_state). Gotcha hit: a source-time IDLE_MARKER global broke the tests' STATE_DIR override — the label must read $STATE_DIR inline. tests/control-center.sh: page-split test now asserts Menu lists / Features does not (absence matched after the pipe); new tests: label follows the marker both ways ignoring stale ENABLED=0, row picks call idle-tune.sh toggle + notify new state, failing toggle reports the error; features full-row test moved idle to the moved-list; menu toggles test expects the idle row and dropped idle from the negative regex. make lint ok; tests/run.sh idle control-center: 220 passed 0 failed.
  Mutation check (Check subagent): idle_label condition swapped to a nonexistent path (one line, bash -n valid, diff verified) — tests/control-center.sh RED with 'FAIL idle label with the marker present' (154 passed, 1 failed); sibling 'returns to Disable once the marker is gone' stayed green as expected. Restored byte-identical from backup (empty diff, trailing newline verified), green re-run 155 passed 0 failed.
  REVIEW (both axes): Standards — no hard violations; two judgement-call Duplicated-Code notes (marker test in idle_label/idle_toggle; repeated menu_page stub subshells in the new tests) left as-is, matching the file's existing inline-stub style; subtask ticks added. Spec — clean: all ticket items implemented, no scope creep, failure notify implements spec story 6; one pre-existing observation: Features still lists four have-gated state-file rows (emoji/recorder/greeter/lid) — predates 198, ticket wording broader than the diff, not acted on. Post-review: make lint ok, tests/control-center.sh 155 passed.
