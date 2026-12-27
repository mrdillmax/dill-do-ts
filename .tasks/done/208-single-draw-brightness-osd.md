# Single-draw brightness OSD

**What to build:** pressing the brightness keys shows the swayosd OSD in one
pass — icon plus progress bar, no text-only variant flickering for a
millisecond — and a run of the brightness helper with `--osd` logs exactly
one `swayosd-client` invocation carrying `--custom-progress` and no
`--custom-message`.

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [x] The brightness helper's OSD call is a single custom-progress action
      with the brightness icon; the message flag is gone.
- [x] The stubbed brightness test pins one invocation with the fraction and
      the absence of the message flag; without `--osd` nothing is logged.
- [x] Mutation check recorded: re-adding the message flag turns the test red.
- [x] The swayosd tool reference records that one client call with both
      message and progress flags draws the OSD twice.

---
date: 2026-12-27
commit: `d1e4c5a`
files: `modules/hypr/.local/bin/brightness-adjust.sh tests/brightness.sh docs/agents/tool-docs/swayosd.md`
check: Press brightness keys with fast repeats: swayosd OSD shows icon + progress bar only, no 'Brightness N%' text flash.
done: Brightness keys draw the swayosd OSD once (icon+bar); no text flash on fast presses.
notes: Q6(a): the OSD is a single --custom-progress action with the icon, no --custom-message; the flicker mechanism was verified against swayosd 0.3.2 (one client call carrying both flags pushes two D-Bus actions). Mutation: re-adding --custom-message turns tests/brightness.sh RED on "FAIL OSD drew twice or sent a message" (7/8); restoring leaves GREEN 8/8 and a clean diff.
