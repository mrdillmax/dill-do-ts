# Spec: File override for repo-tool changes

Spec for tickets 216-219 and 221 (File override feature); move it with the
last ticket. Number 220 is intentionally unused: the external review folded
migration into the surface tickets.

## Problem Statement

User changes made through repo tools land in repo-owned files or live copies
the installer regenerates: mouse overrides, monitor/workspace presets, the
dock layout and the cursor choice all write hosts/<host>/ through stow
symlinks or copy over live files. The dirty tree blocks git pull; ./install.sh
clobbers live-only choices (dock layout) and the repo never receives the
changes cleanly.

## Solution

A File override layer under the state directory: every repo-tool write is
redirected to `overrides/<name>`, consumers resolve the override ahead of the
hosts/<host>/ base through one shared helper, and the installer publishes the
winning source. Untouched files keep following the repo; deleting an override
returns tracking. Each surface migrates its own existing state under shared
rules (never overwrite an override; confirm before restoring a repo file).

## User Stories

1. As a dotfiles user, I want my mouse overrides to survive ./install.sh and git pull, so that tuning never has to be redone.
2. As a dotfiles user, I want my workspace/monitor preset edits to survive reinstalls, so that my layout choice sticks.
3. As a dotfiles user, I want the monitor-layout watchdog rollback to undo only its own trial change, so that a failed experiment does not silently freeze repo tracking.
4. As a dotfiles user, I want my dock layout choice to survive the next install, so that install.sh stops clobbering it.
5. As a dotfiles user, I want the cursor picker's interactive choice stored as an override, so that it survives reinstall without dirtying the repo.
6. As a dotfiles user, I want a non-interactive cursor default to never create an override, so that defaults keep following the repo.
7. As a dotfiles user, I want untouched files to keep following the repo, so that upstream tuning still reaches me.
8. As a dotfiles user, I want deleting an override to restore repo tracking, so that I can rejoin upstream with one documented action.
9. As a dotfiles user, I want the installer to warn when upstream changed a file I overrode, so that I know my override may shadow new tuning.
10. As a dotfiles user, I want install --dry-run to show which source wins for each target, so that I can preview before installing.
11. As a dotfiles user, I want existing uncommitted hosts edits migrated once, so that past work is not lost.
12. As a dotfiles user, I want the migration to ask before adopting a live dock layout that differs from the repo, so that an upstream change is not mistaken for my choice.
13. As a dotfiles user, I want the migration to be safely re-runnable, so that a failed run costs nothing.
14. As a dotfiles user, I want a warning when HyprMod already edits the same key/monitor/cursor as a repo tool, so that I know my change will be masked.
15. As a dotfiles user, I want a documented promotion path (copy override to hosts/, commit, delete override, republish), so that I can contribute a tuned file back to the repo.
16. As a maintainer, I want one resolver helper shared by installer, watchdog and renderers, so that consumers cannot disagree about the winning source.
17. As a maintainer, I want every redirected writer verified by an empty `git status --porcelain` after running the tool, so that the repo stays clean by construction.
18. As a maintainer, I want overrides out of managed.tsv and preserved on uninstall, so that removal never destroys user state.
19. As a maintainer, I want the surface → writer → winner table shipped with the helper, so that future tools know where their writes belong.
20. As a maintainer, I want the terminology split (File override vs User overlay) recorded, so that the two mechanisms do not converge by accident.

## Implementation Decisions

- Location: flat `overrides/` under the state directory
  (${XDG_STATE_HOME:-~/.local/state}/dotfiles); machine-local, no host
  component (the state dir is already per-host). The installer lists active
  overrides.
- Helper API (one resolver for all consumers, read-time precedence):
  `override_source NAME` (override if present, else hosts base),
  `override_write NAME` (reads new content from stdin, seeds the base hash on
  first write, replaces atomically; task 216 replaced the earlier
  `override_edit NAME` path-returning helper), `override_publish NAME` (atomic
  temp+mv replacement of the live target; never writes through a stow
  symlink). The helper also carries the shared migration rules (never
  overwrite an existing override; confirm before restoring any repo file) and
  the shadow-check function.
- Consumers rewired to override_source: the installer's hosts consumption
  (input.lua copy, monitors render, dock copy, cursor read), the workspaces
  editor path, the watchdog.
- Writers redirected to override_write: mouse-tune save_state, control-center
  focus_mouse_persist, ws_write_preset, monitor-layout preset apply +
  restore_previous, monitor-profiles set-layout, cursor picker (interactive
  choice only).
- Override creation rules: only explicit user changes seed an override; the
  watchdog rollback deletes an override that did not exist before the trial
  change; the seed stores the base hash and the installer warns when upstream
  changed since.
- Migration: each surface migrates its own existing state — seed overrides
  only from hosts files with uncommitted changes; for the live dock layout
  show the diff and ask (a live/repo difference is not proof of user choice).
- HyprMod interaction: every surface runs the helper's shadow-check against
  hyprland-gui.lua and warns when its change will be masked; no tool edits
  the foreign file. Verified scope (hyprmod 0.7.0 a791fa0 + hyprland-config
  0.9.22): monitors.conf.sh (hl.monitor per owned output, hl.workspace_rule)
  and the cursor theme (XCURSOR_THEME/HYPRCURSOR_THEME env lines) can be
  shadowed; input overlap is limited to global input:* keys (HyprMod never
  writes per-device device: keys); monitor-profiles.conf is never read by
  Hyprland (shell config for the hotplug watcher) — no dock overlap.
  Shadowing only applies once the hyprland-gui.lua hook lands (ticket 212).
  Priority: for Hyprland options hyprland-gui.lua loads last and wins
  (ADR 0011).
- Promotion: documented manual `cp` from override to hosts/<host>/<file>,
  commit, then delete the override and republish; scripts/sync.sh pull stays
  modules/-only.
- Terminology: GLOSSARY "File override" distinct from "User overlay"; ADR
  0011 records the decision and priority.
- Uninstall: overrides are not managed rows; published live targets become
  regular files — the helper ticket and each surface with such a target
  verify uninstall behavior.

## Testing Decisions

- External behavior only: run each redirected writer, then assert
  `git status --porcelain` is empty, and that the saved choice survives a
  repeated install pass (the published target keeps the override content).
- Helper tests assert precedence, seed-once, base-hash warning, shadow-check
  hit, atomic publish not through a symlink; install dry-run lists the
  winning source and creates nothing.
- Migration tests: re-run safety, uncommitted-only selection, diff-and-ask
  for dock.
- Prior art: the stub pattern (tests/AGENTS.md), the control-center test
  stubs, the install dry-run fixture.
- Every new test carries a mutation check recorded in the task notes.
- Visual/live checks defer to the user's verification after ./install.sh.

## Out of Scope

- Manual edits to other stow-linked module files (waybar, rofi, kitty, …): a
  known limitation; an overlay for modules/ files would be a separate task.
- Extending scripts/sync.sh pull to hosts/.
- Forcing HyprMod to avoid writing particular keys.
- Bind editing (covered by the HyprMod user overlay, tickets 210-214).
- Key-level merging inside an overridden file.

## Further Notes

- External consultation verdict (relayed 2026-12-27) settled the layout,
  application point, write redirection and migration rules; its claims were
  checked against lib/install.sh, lib/dock.sh, mouse-tune.sh,
  dotfiles-monitor-layout.sh, dotfiles-control-center, lib/monitors.sh and
  lib/cursor.sh.
- External review (relayed 2026-12-27) folded migration into the surface
  tickets, moved the shadow-check into the helper and the uninstall check
  into the behavior tickets; number 220 stays unused.
- HyprMod write scope verified against upstream hyprmod 0.7.0 (a791fa0) and
  hyprland-config 0.9.22 (retro, 2026-12-27): every write goes through
  config.write_all to the managed hyprland-gui.lua, touched-keys-only.
- ADR 0011 records the decision; GLOSSARY.md defines File override.
- No code dependency on tickets 210-214 (HyprMod); only the shadow-warning
  behavior references hyprland-gui.lua.
