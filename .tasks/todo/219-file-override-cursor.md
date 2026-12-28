# Cursor picker writes a file override

The install-time cursor picker stores an interactive choice as an override; defaults never seed one.

Blocked by: 216 (helper).

- [ ] lib/cursor.sh picker: an interactive selection writes override_write cursor.conf; the non-interactive default path writes nothing.
- [ ] Cursor settings read path consumes override_source cursor.conf.
- [ ] Migration: seed the override from uncommitted hosts/<host>/cursor.conf changes; confirm before restoring any repo file.
- [ ] Shadow warning via the helper's shadow-check for XCURSOR_THEME/HYPRCURSOR_THEME env lines in hyprland-gui.lua; never edit the foreign file.
- [ ] Acceptance: after an interactive run `git status --porcelain` is empty and the saved choice survives a repeated install pass; a default run creates no override.
- [ ] Tests: repo-clean after an interactive run, no override after a default run, choice survives a second install pass; mutation checks recorded in notes.
- [ ] make lint and ./tests/run.sh override install-dry-run green.

Facts:
- lib/cursor.sh picker writes hosts/$HOST_NAME/cursor.conf at install time (proposed-changes log + dry-run line).
- Consultation verdict D3 + notes (relayed 2026-12-27): a non-interactive cursor default must not create an override.
- HyprMod has a cursor theme picker, so the shadow warning matters here most (consultation Q10 answer).
- External review (relayed 2026-12-27): this surface carries its own migration and shadow-check criteria.
