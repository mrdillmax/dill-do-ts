# Spec: HyprMod priority user overlay

Spec for tickets 211-214 (HyprMod user-overlay feature); move it with the
last ticket.

## Problem Statement

User changes to Hyprland configuration either break on the next ./install.sh
or git pull (repo files are stow symlinks into $HOME, so the installer and
updates own them), or dirty the repo working tree when edited in place. No GUI
configures the Hyprland options themselves; the control center covers repo
modules, keybind diagnostics and GTK theming only.

## Solution

Add HyprMod (AUR `hyprmod`, a GTK4/libadwaita settings app for Hyprland) as an
always-installed priority layer: its managed file `hyprland-gui.lua` lives
outside the repo, loads last in the Hyprland config orchestrator, and carries
every user change with priority over the dotfiles base while surviving
reinstalls and updates. The base stays the source of truth for options the
user never touched (HyprMod saves only touched keys). Bind editing moves from
the control center's keybinds page to HyprMod; GTK theming stays with nwg-look.

## User Stories

1. As a dotfiles user, I want HyprMod installed by default, so that the settings GUI is always available without extra steps.
2. As a dotfiles user, I want my HyprMod changes to outrank the repo config, so that tuning takes effect immediately and stays effective.
3. As a dotfiles user, I want my changes stored outside the repo, so that install.sh and git pull never clobber them.
4. As a dotfiles user, I want untouched options to keep following the repo config, so that upstream tuning still reaches my session.
5. As a dotfiles user, I want HyprMod's window floating and centered, so that it behaves like the other settings apps (pavucontrol, nwg-look).
6. As a dotfiles user, I want one bind editor, so that base binds and user binds cannot disagree.
7. As a dotfiles user, I want duplicate key combos flagged, so that a repo bind added after my override cannot silently double-fire.
8. As a dotfiles user, I want recovery from a bad overlay documented, so that a broken experiment does not take the session down without a known fix.
9. As a maintainer, I want the layer boundary documented, so that future features do not re-litigate it: task 092 judged "HyprMod external GUI" NOT A FIT; this spec supersedes that verdict within the boundary it defines.

## Implementation Decisions

- Layering: base fragments < user overlay < runtime scripts/event callbacks. The overlay loads last, after all sections including window rules.
- Hook form (external consultation verdict, verified against HyprMod source): an existence-guarded literal `require` call, not `pcall(dofile, …)` — HyprMod's setup detection and Hyprland's autoreload recognize the require form; the pcall form is missed by detection's text fallback, and setup would then write the include via os.replace on the unresolved path, replacing the stow symlink with a regular file. Errors in the overlay are not swallowed; recovery is documented (rename the file, reload).
- Overlay file: HyprMod's default managed path `hyprland-gui.lua` (Lua mode, since the config is Lua); no GSetting config-path change.
- Packages: catalog entry for hyprmod (AUR, default yes) plus a lua entry — HyprMod needs a Lua interpreter to read/write Lua configs and the AUR package does not depend on it.
- Bind semantics: binds stack in Hyprland; HyprMod emits an unbind before each replacement bind, so no repo-side unbind logic. Known gap: a repo bind added later on a combo the overlay binds without an unbind double-fires until the next HyprMod save — mitigated by duplicate-combo detection in the cheatsheet's broken-bind check. Submap caveat: unbind removes the combo from every context.
- Control-center surgery: the keybinds page loses "Edit a bind" and "Delete a bind" (user decision), keeps read-only view/broken/free-keys. Accepted losses: HyprMod cannot delete a base bind (workaround: override the combo with a no-op exec); binds with opaque callbacks are read-only there.
- Window rule: float + center + size, matching the existing settings-app rules pattern; class matched on the GTK application id `io.github.bluemancz.hyprmod`.
- Boundary: nwg-look keeps GTK theming; HyprMod owns Hyprland options and the cursor setting (documented as taking precedence over nwg-look's).
- No dedicated module: pavucontrol precedent (catalog + rules in the Hyprland module + test); a module would have no files to stow.
- Known HyprMod caveats to document, not fix: profile apply replaces the whole managed file (binds included); the 800 ms auto-save makes experiments permanent; restart HyprMod after git pull/install.sh so its view of base binds is fresh; the file is outside git (no backup); rule last-wins is partial (opacity clean, no_blur/static effects not); monitors/env later-wins expected but untested upstream.

## Testing Decisions

- Tests assert external behavior only: catalog rows pass the existing catalog-format test; a new hyprmod test asserts the hook form and position, the window rule, the control-center page surgery and duplicate-combo detection; config-load safety is proven with `Hyprland --verify-config` in a temporary $HOME, with and without an overlay file present.
- Existing seams preferred: the catalog-format test, the control-center test (stub pattern; absence checks anchored after the pipe per the task 181 gotcha), the install dry-run fixture.
- Prior art: the pavucontrol/nwg-look rules and their tests; the hypr-float test pattern for stubbing.
- Every new test carries a mutation check recorded in the task notes (tests/AGENTS.md).
- The visual check (float/center) defers to the user's live verification after ./install.sh.

## Out of Scope

- Generalizing the user-overlay pattern to other user-made changes (cheatsheet edits, tuner outputs) — future task.
- Rewriting binds-cheatsheet to edit the overlay instead of repo files.
- GTK theming; hyprpaper/hypridle/hyprlock pages (upstream roadmap).
- A dedicated modules/hyprmod/ module (nothing to stow).

## Further Notes

- The consultation verdict (external model, relayed 2026-12-27) settled the hook form and precedence semantics; its HyprMod source claims were verified against the upstream clone before adoption (unbind emission, require-form detection, os.replace write path).
- "Upstream" citations resolve against BlueManCZ/hyprmod@main (hyprmod/core/setup.py, hyprmod/binds/override_state.py, hyprmod/core/config.py).
- ADR 0010 records the layering decision; GLOSSARY.md defines User overlay.

---
date: 2026-12-28
commit: `3515a05`
files: `docs/system.md docs/architecture.md .tasks/doing/214-hyprmod-docs.md`
check: Verified together with task 214 (HyprMod docs).
done: Moved with the last HyprMod ticket (214), verified live by the user.
