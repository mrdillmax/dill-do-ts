# Waybar failed-units badge posts notification

Clicking the waybar failed-units badge posts a critical notification listing the
failed units (or "no failed units") instead of opening a terminal window.

Blocked by: none. Spec: 200. Status: ready-for-agent.

- [x] The `config.jsonc` failed-units on-click posts a notification and carries no terminal reference.
- [x] The notification uses critical urgency; the body lists the failed units, or states there are none.
- [x] `tests/waybar-update.sh` extended: a jq assertion that the on-click no longer references a terminal and posts a notification; the stub harness proves the notification fires.
- [x] Mutation check recorded in the task notes.
- [x] `make lint` and `./tests/run.sh waybar-update` pass.

---
date: 2026-12-28
commit: `95285a9`
files: `modules/waybar/.config/waybar/config.jsonc tests/waybar-update.sh`
check: 1. Force a failed unit (e.g. systemctl --user start a unit that fails) so the badge appears, then click it: a critical (sticky) notification lists the failed units; no terminal opens. 2. With no failed units the badge is hidden; after reset-failed confirm the badge disappears.
done: Failed-units click posts one critical sticky notification listing the failed units with no terminal; badge hides at zero and after reset-failed.
notes: Baseline before the change: tests/waybar-update.sh 23 passed / 0 failed, make lint ok.
  Decision: task 203's checklist requires critical urgency on the failed-units click, which supersedes task 200's 'status reads post normal urgency' note — the badge only appears on failures (waybar-units.sh hides itself at count 0), so the notification is a failure report and critical matches spec 200's 'failures post a critical (sticky) notification'. dunstify/notify-send both take -u critical (docs/agents/tool-docs/dunst.md); dunstrc urgency_critical already sets timeout = 0 (sticky).
  Change: modules/waybar/.config/waybar/config.jsonc custom/units on-click now passes -u critical to dunstify and to the notify-send fallback. tests/waybar-update.sh: the jq assertion additionally requires '-u critical'; a stub harness (systemctl/dunstify/notify-send/kitty stubs in $work/unitsbin) runs the extracted on-click through sh -c exactly as waybar's forkExec does (execl /bin/sh -c, verified in util/command.hpp) and asserts: critical notification lists the failed units, kitty log stays empty, empty list reports 'No failed units', and the notify-send fallback fires when dunstify is absent. Needed a sh symlink in $work/core because the harness runs sh with PATH=$work/unitsbin:$work/core.
  After the change: tests/waybar-update.sh 26 passed / 0 failed, make lint ok.
  Mutation check (Check subagent): removed ' -u critical' from both dunstify and notify-send in the custom/units on-click (diff-verified change) -> 23 passed / 3 failed with exactly the expected red lines: 'FAIL failed-units click:' (jq assertion), 'FAIL units notification:' and 'FAIL notify-send fallback:' (stub harness). Restored from the backup, diff clean, trailing newline kept; re-run 26 passed / 0 failed.
  Standards review (subagent): 0 hard violations, 4 judgement calls — all fixed in the diff: duplicate kitty stub replaced with a symlink to the existing $work/bin stub; the fallback case now calls run_units_click instead of inlining; the empty-list comment no longer promises a body check it does not make; $work/unitsbin kept as its own bin dir (matches the per-case stub dir refinement recorded for task 200). After the fixes: 26 passed / 0 failed, shellcheck ok, make lint ok.
  Correction: the baseline line above says 23 passed; HEAD actually runs 22 passed (22 pass sites in HEAD's tests/waybar-update.sh, confirmed by grep and the Spec reviewer's run) — 23 was the mutated run's pass count, misrecorded as baseline. Spec review (subagent): (a) stale checkboxes fixed; (b) the harness covers beyond the bare checklist wording — accepted: the '-u critical' jq assertion is what the mutation check records against, the empty-list case is checklist item 2 and spec 200 story 4, and the notify-send fallback is the config's own second branch; (c) no wrong-implementation findings.
