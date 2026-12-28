# doctor: waybar reload check fires inverted

The Waybar staleness check in `scripts/doctor.sh` warns "Waybar started
before its config changed" under the condition that actually means waybar
started *after* the change: `elapsed < $(date +%s) - modified` compares the
process uptime (`ps -o etimes`) with the seconds since the config mtime
(`stat -c %Y`), so the warn fires exactly when no reload is needed and stays
silent when one is. Found by the 188 comment audit; verified against the
code, not a live run.

- [ ] Flip the comparison so the warn fires when waybar started before the
      config mtime; confirm both directions with the two commands' semantics
- [ ] Cover both directions with a test (stale waybar warns, fresh does not);
      pick the home per tests/AGENTS.md — doctor is read-only, so a stubbed
      unit test is the likely fit
- [ ] `make lint` + matching tests pass

---
date: 2026-12-28
commit: `4113cfb`
files: `scripts/doctor.sh tests/doctor-waybar-reload.sh`
check: live doctor run after ./install.sh: the Waybar section warns 'Waybar started before its config changed; reload it with SIGUSR2' only when the running waybar predates config.jsonc's mtime, and stays quiet after a fresh start or reload
done: Doctor warns about a stale waybar only when the process predates config.jsonc and stays quiet after fresh start or reload.
notes: Semantics verified against the two commands: ps -o etimes= = process uptime in seconds (start = now - elapsed); stat -c %Y = config mtime as epoch seconds. started-before-modified <=> now - elapsed < modified <=> elapsed > now - modified. doctor.sh:596 has '<', so the warn fires exactly when waybar started AFTER the change (inverted, as the task says). Fix: flip to '>'. Test plan: tests/doctor-waybar-reload.sh mirroring tests/doctor-managed.sh (getent stub pins REAL_HOME, XDG_STATE_HOME fixture), plus pgrep/ps/stat/date stubs with a fixed clock NOW=1900000000, modified=NOW-600; stale elapsed=1200 must warn, fresh elapsed=300 must stay quiet; stub invocation counts prove both runs reached the check.
  TDD cycle: tests/doctor-waybar-reload.sh red on the inverted code ('FAIL a stale waybar did not warn' + 'FAIL a fresh waybar warned anyway', stub-counts check green), green after flipping '<' to '>' in scripts/doctor.sh:596 (3 passed). make lint ok; shellcheck clean; tests/doctor-managed.sh, tests/diag-output.sh, tests/module-package-gate.sh all rc=0. Fixture: fixed clock NOW=1900000000, modified=NOW-600, stale elapsed=1200, fresh elapsed=300; delegating stat/date stubs fall through to the real tools for other call sites.
  Mutation check (Check subagent): flipped '>' back to '<' in scripts/doctor.sh -> test red with 'FAIL a stale waybar did not warn' + 'FAIL a fresh waybar warned anyway' (stub-counts stayed green); restored from /tmp/opencode/doctor.sh.bak, diff clean, trailing newline ok; green again 3 passed rc=0. The test kills the mutation.
  Review (code-review skill, HEAD as fixed point): Spec axis no findings; Standards axis no hard violations, two judgement notes. Addressed: added a boundary run (elapsed == seconds-since-change, quiet) killing a '>=' mutant — verified inline: '>=' mutant -> FAIL 'a waybar started at the mtime warned anyway', restored -> 4 passed rc=0; stub counts raised to 6/3/3. Kept exact stub counts despite the coupling note: they prove every run reaches the check (an early death fails loudly). make lint ok, shellcheck ok, tests/doctor-managed.sh + diag-output.sh + module-package-gate.sh rc=0.
