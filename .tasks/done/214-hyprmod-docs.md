# Document the user overlay boundary and caveats

User-facing and architecture docs so the layer and its sharp edges are discoverable.

- [x] docs/system.md: User overlay section — what it is, precedence order (base fragments < overlay < runtime scripts), recovery from a bad save (rename hyprland-gui.lua, reload), and the caveat list: profile apply replaces the whole managed file; auto-save (800 ms) makes experiments permanent; restart HyprMod after git pull/install.sh; the file is outside git (no backup); binds stack and unbind removes combos from every submap; rule last-wins is partial (opacity clean, no_blur/static effects not); cursor setting owned by HyprMod over nwg-look.
- [x] docs/architecture.md: config-flow note — hook position at the end of the orchestrator, why the guarded require form, layering rationale (ADR 0010).
- [x] Move the spec file 210-hyprmod-overlay-spec.md with this ticket (task-move.sh), so it does not stay orphaned in todo/.
- [x] make lint green.

Facts:
- docs/AGENTS.md maps the user-facing configuration overview to docs/system.md and requires docs/architecture.md updates when the install/config flow changes.
- Caveat list sources: consultation verdict 2026-12-27 (external model); upstream HyprMod behavior (auto-save, profile apply, touched-keys-only save).

---
date: 2026-12-28
commit: `3515a05`
files: `docs/system.md docs/architecture.md .tasks/doing/214-hyprmod-docs.md`
check: 1. docs/system.md has a User overlay section covering precedence, recovery (rename hyprland-gui.lua, hyprctl reload) and every caveat list item. 2. docs/architecture.md User overlay hook note describes the last-block require hook and links ADR 0010.
done: Docs-only: system.md User overlay section (precedence, recovery, caveats) and architecture.md overlay hook note, verified live by the user.
notes: Spec 210 moves with this ticket (final HyprMod ticket; 211-213 unverified). All changes are docs: docs/system.md section, docs/architecture.md note.
  Docs-only change, no test changes; make lint ok, tests/run.sh check-task-files task-move green. Spec 210 moved to unverified with this ticket. Reviewed inline (prose claims checked against hyprland.lua, ADR 0010 and the task 210 spec).
