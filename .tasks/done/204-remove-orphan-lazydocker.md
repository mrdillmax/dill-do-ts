# Remove orphaned LazyDocker launcher

The orphaned LazyDocker `.desktop` launcher and its tool-doc references are
removed; the catalog guard that keeps Docker packages out stays.

Blocked by: none. Spec: 200. Status: ready-for-agent.

- [x] `lazydocker.desktop` removed from `modules/control-center/.local/share/applications/`.
- [x] LazyDocker-as-a-live-kitty-caller references removed from `docs/agents/tool-docs/kitty.md` and `INDEX.md`.
- [x] The `tests/catalog.sh` Docker-absence guard stays untouched and passing.
- [x] A file-absence assertion added to an existing test.
- [x] `make lint` and the matching test pass.

---
date: 2026-12-28
commit: `ec1502c`
files: `modules/control-center/.local/share/applications/lazydocker.desktop docs/agents/tool-docs/kitty.md docs/agents/tool-docs/INDEX.md tests/control-center.sh`
check: 1. After ./install.sh, confirm the LazyDocker application entry is absent from the desktop launcher. 2. Confirm the kitty tool docs no longer list LazyDocker as a live caller; the catalog guard and control-center absence test remain green.
done: LazyDocker desktop entry is gone from the launcher and kitty docs no longer list it; catalog and control-center absence tests stay green.
notes: Spec: .tasks/unverified/200-notify-over-terminal-spec.md. Orphan tracked at modules/control-center/.local/share/applications/lazydocker.desktop; stale refs at docs/agents/tool-docs/kitty.md:36,559,561 and INDEX.md:82. Keep tests/catalog.sh:15 Docker-absence guard; add absence assertion to existing tests/control-center.sh using established ! -e pattern near existing control-center absence checks.
  Baseline after implementation: ./tests/run.sh control-center -> 192 passed / 0 failed (control-center + control-center-rofi); ./tests/run.sh catalog -> 26 passed / 0 failed; make lint -> ok. Catalog guard untouched.
  Mutation check (Check subagent): with a temporary empty lazydocker.desktop recreated, bash -n passed and tests/control-center.sh went red with exactly 'FAIL LazyDocker desktop entry still exists' (160 passed / 1 failed). After removing it, green: 161 passed / 0 failed and 'PASS LazyDocker desktop entry is gone'. Temp file removed; no tracked diff residue; applications directory contains only dotfiles-control-center.desktop.
  Review (two axes). Standards: 1 hard finding — task subtasks were unticked after implementation; fixed by ticking all five boxes. No baseline smells. Spec: 0 findings; checklist and spec 200 lines 36, 76-81, 102-103, 119 satisfied. Full verification after review: make check -> lint ok, 85 test files / 1404 passed / 0 failed, audit 16 passed / 3 sandbox warnings / 0 failed, doctor 27 OK / 11 sandbox warnings / 0 FAIL / 10 skipped.
