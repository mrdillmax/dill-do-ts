# Add hyprmod and lua catalog entries

Two Catalog entries so the installer always installs HyprMod and the Lua interpreter it needs.

- [x] Catalog row for hyprmod: category Hyprland, role pkg, default yes, host/gpu any, aur yes, description naming the settings app and its user-overlay role (column order per packages/catalog.tsv header; the hyprsunset row is the AUR format precedent).
- [x] Catalog row for lua: default yes, aur no, description "Lua interpreter HyprMod reads/writes Lua configs with (not an AUR dep of hyprmod)"; category matching neighboring system rows.
- [x] ./tests/run.sh catalog and install-dry-run green; mutation check on the new rows (break one, expect red, restore, green) recorded in the task notes.
- [x] make lint green.

Facts:
- hyprmod AUR 0.7.0-1 depends on gtk4, libadwaita, python, python-gobject, python-hyprland-{config,monitors,schema,socket,state}; lua is not among them (upstream README) — hence the separate row.
- User decision 2026-12-27: always installed (default yes), like the nwg-look and pavucontrol rows.
- tests/catalog.sh pins the 8-column format and the aur marker values.

---
date: 2026-12-28
commit: `bb13c53`
files: `packages/catalog.tsv .tasks/doing/211-hyprmod-catalog.md`
check: 1. ./install.sh: the package picker shows hyprmod (Hyprland category, AUR marker) and lua (System) pre-checked by default. 2. After install: command -v hyprmod lua resolves and hyprmod opens its GTK settings window. (Overlay wiring, window rule and docs are tasks 212-214.)
done: Catalog rows for hyprmod and lua verified live: picker shows both pre-checked, command -v resolves both and hyprmod opens the GTK settings window.
notes: Rows added: lua (System, between less and mokutil, aur no, default yes, description verbatim from the ticket) and hyprmod (Hyprland, between hyprlock and hyprpicker, aur yes, default yes, desc 'GTK4 settings app for Hyprland; user changes persist in a Lua overlay outside the repo'). Alphabetical placement per section. No test changes: spec 210 says catalog rows pass the existing format test (precedent b681f90 added rows without pinning them). Checks: tests/catalog.sh + tests/install-dry-run.sh green (34 passed, 0 failed); make lint ok. Mutation (Check subagent): removed the tab before the final 'yes' on the hyprmod row (7 columns) -> RED 'FAIL a catalog row has a wrong column count or an invalid aur value' (25 passed, 1 failed); restored from a backup copy, cmp identical, green again (26 passed, 0 failed). Working-tree caveat: unrelated uncommitted hyprsnow work sits in the tree (modules/hyprsnow/, lib changes, the hyprsnow catalog line, task 233 blocked); the commit must stage ONLY the lua+hyprmod lines and the task file (git hash-object + update-index from HEAD+2 rows), never the hyprsnow line.
  Code review (Standards + Spec axes, fixed point 390172e, pre-commit): both clean - Standards: 1 judgement call (no tests/hyprmod.sh; that file belongs to task 212, accepted deviation per spec 210); Spec: 0 findings. Commit bb13c53 stages only the lua+hyprmod rows and the task file via git plumbing; the unrelated uncommitted hyprsnow (task 233) work in the tree is untouched. Body checkboxes ticked before the move.
