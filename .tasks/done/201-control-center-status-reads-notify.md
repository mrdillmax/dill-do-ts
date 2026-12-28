# Control-center status reads post notifications

Picking **Lid status** (lid page) or **Monitor → Status** in the control center
runs the status command and posts its output as a desktop notification instead
of opening a terminal window.

Blocked by: none. Spec: 200. Status: ready-for-agent.

- [x] "Lid status" posts a notification carrying `lid-handler.sh status` output; no terminal window opens.
- [x] "Monitor → Status" posts a notification carrying `monitor-profiles.sh status` output; no terminal opens.
- [x] Both notifications go through the existing `notify()` helper (app-name styling) at normal urgency.
- [x] `tests/control-center.sh` extended: stub the notifier and kitty, drive both actions, assert the notify log is written and the kitty log stays empty.
- [x] Mutation check recorded in the task notes (red on regression, green on restore).
- [x] `make lint` and `./tests/run.sh control-center` pass.

---
date: 2026-12-28
commit: `086b98e`
files: `modules/control-center/.local/bin/dotfiles-control-center tests/control-center.sh`
check: 1. Menu -> Lid status (laptop only): a 'Control Center' notification carries the lid state; no terminal window opens.
  2. Configuration -> Monitors -> Status: a notification carries the monitor profile; no terminal opens.
done: Lid status and Monitors Status post a normal notification with the read result and no terminal opens.
notes: Behavior and tests already shipped in 086b98e (task 200 spec commit): notify_status() at both call sites; tests/control-center.sh section 'Status reads post a notification instead of a terminal (task 200)' drives both actions. Checklist's 'stub the notifier and kitty' is met by the notify/run_terminal function stubs: the regression path is a call site invoking run_terminal, which a PATH-level kitty stub would not catch. Baseline before mutation: ./tests/run.sh control-center 191 passed, make lint ok.
  Mutation re-check (Check subagent, both call sites back to run_terminal in one pass): bash -n ok; exactly two FAIL lines ('lid status:' and 'monitor status:', 158/160 checks); restored via git checkout, diff clean, trailing newline kept; re-run 160/160 green. Same mutations task 200 recorded as M1/M2. No code diff in this session: behavior and tests verified against the checklist inline (notify_status call sites, normal-urgency notify() path, both test blocks), review agents skipped per the empty-diff rule.
