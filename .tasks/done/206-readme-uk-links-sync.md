# README.uk.md Links: add Architecture and Authoring entries

`README.md`'s Links section lists Architecture and Authoring; the
`README.uk.md` "Посилання" section does not (checked 2026-12-24). Sync the
pair so the uk section carries the same entries in the same order.

- [x] Add the two missing entries to the `README.uk.md` Links section,
  between Концепції and Ліцензії, with Ukrainian labels (docs/architecture.md
  and docs/authoring.md have no uk translations; link them directly, as the
  section already does for docs/modules.md)

---
date: 2026-12-28
commit: `6448897`
files: `README.uk.md`
check: open README.uk.md locally or on GitHub: the Посилання section lists Архітектура (docs/architecture.md) and Розширення та механіка (docs/authoring.md) between Концепції and Ліцензії; both links open the existing docs
done: README.uk.md Посилання lists Архітектура and Розширення та механіка between Концепції and Ліцензії, both links resolve.
notes: Blocked by: none. Blocks: none. Found during task 190 (README structure fixes), which added only the wording its checklist asked for.
  Implemented: added 'Архітектура' (docs/architecture.md) and 'Розширення та механіка' (docs/authoring.md) entries to README.uk.md Посилання, between Концепції and Ліцензії, same order as README.md Links. Both docs have no uk translations; linked directly, as the section already does for docs/modules.md. Labels chosen fresh (no existing uk naming in repo); descriptions mirror the English ones. make lint ok; no tests cover the README links section (grep over tests/ found only fixture uses of README). Unrelated working-tree change observed: .tasks/doing/205-doctor-waybar-reload-condition.md moved to unverified/ (parallel change, not touched by this task).
