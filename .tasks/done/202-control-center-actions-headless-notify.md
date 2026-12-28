# Control-center passwordless actions run headless and report by notification

**Pull repo** and **Spicetify** in the control center run detached in the
background and post a result notification (success, or a critical failure that
points at a terminal) instead of opening a terminal window.

Blocked by: none (runs after 201; shared test file, not a hard dependency).
Spec: 200. Status: ready-for-agent.

- [x] Prefactor first: `notify()` gains an optional urgency argument, default normal; existing callers unchanged.
- [x] "Pull repo" runs `git pull --ff-only` detached and posts a result notification; no terminal opens.
- [x] "Spicetify" runs `spicetify backup apply` detached and posts a result notification; no terminal opens.
- [x] A non-zero exit posts a critical notification advising the user to open a terminal for interactive resolution.
- [x] `tests/control-center.sh` extended: stub git/spicetify/notifier/kitty; assert the command ran, a result notification posted, and the kitty log stays empty; cover the failure path posting critical.
- [x] Mutation check recorded in the task notes.
- [x] `make lint` and `./tests/run.sh control-center` pass.

---
date: 2026-12-28
commit: `086b98e`
files: `modules/control-center/.local/bin/dotfiles-control-center tests/control-center.sh`
check: 1. Update -> Pull repo: a 'Control Center' notification 'Dotfiles repo pulled' arrives; no terminal window opens.
  2. Update -> Spicetify: notification 'Spicetify applied'; no terminal opens.
  3. Failure path (e.g. a divergent branch): a critical sticky notification carrying the reason and 'open a terminal to resolve it'.
done: Pull repo and Spicetify run headless with a normal notification, and failures post a critical sticky notification with the reason; no terminal opens.
notes: Baseline: implementation and tests already shipped in 086b98e (task 200 spec commit, landed alongside task 201): notify() carries the --critical flag (default normal urgency, existing callers unchanged); run_detached_and_notify() runs both password-free actions detached — update_page 'Pull repo' -> git -C $ROOT pull --ff-only, 'Spicetify' -> spicetify backup apply — and a non-zero exit posts notify --critical with the last output line plus 'open a terminal to resolve it'. tests/control-center.sh covers both actions (PATH stubs for git/spicetify log the calls; notify/run_terminal function stubs stand in for the notifier and kitty; the terminal-log files are asserted absent) plus the failing-pull critical path and the urgency pass-through. This session: no code diff; every checklist item verified inline against modules/control-center/.local/bin/dotfiles-control-center and tests/control-center.sh. make lint ok; ./tests/run.sh control-center: 191 passed, 0 failed.
  Mutation check (Check subagent, both update_page call sites back to run_terminal --hold in one pass): bash -n ok; bash tests/control-center.sh red with exactly the three targeted fail branches ('FAIL update pull:', 'FAIL failed headless pull: notify=', 'FAIL spicetify apply:'); restored from a pre-mutation copy, git diff clean, trailing newline kept; green re-run 160 passed 0 failed. Review: no code diff this session (behavior and tests shipped in 086b98e); every checklist item verified inline against dotfiles-control-center and tests/control-center.sh; review agents skipped per the empty-diff rule, as task 201 recorded.
