# File override helper and dock layout surface

The overrides layer works end to end on the dock layout: writers redirect, consumers resolve, the existing dock choice migrates, dry-run shows the winner.

Blocked by: none (first ticket of the feature).

- [ ] New lib/override.sh: override_source NAME (override if present, else hosts/<host> base), override_edit NAME (seed from base on first write, store the base hash beside it, return the path), override_publish NAME (atomic temp+mv to the live target, never write through a stow symlink); shared migration rules (never overwrite an existing override; confirm before restoring any repo file); a shadow-check function scoped per verification — monitors/workspaces keys, global input:* keys, cursor env theme; never monitor-profiles.conf, never per-device input keys — reporting when hyprland-gui.lua masks a repo tool's write; a comment block carrying the surface → writer → winner table (input.lua, monitors.conf.sh, monitor-profiles.conf — no HyprMod overlap, cursor.conf, hyprland-gui.lua last for Hyprland options).
- [ ] lib/dock.sh install_dock_conf publishes override_source monitor-profiles.conf instead of the plain repo copy.
- [ ] monitor-profiles.sh set-layout writes override_edit monitor-profiles.conf and override_publish to the live file instead of editing the live file directly.
- [ ] Dock migration: a live-only dock choice seeds the override — the live-vs-repo diff is not proof of user choice, so show the diff and ask; never overwrite an existing override (re-runnable).
- [ ] install --dry-run lists the winning source per override target and creates nothing.
- [ ] Uninstall: verify published live targets (now regular files) against uninstall behavior; overrides are not managed rows and are preserved.
- [ ] New tests/override.sh per tests/AGENTS.md: precedence, seed-once, base hash stored, publish does not follow a stow symlink (repo untouched), shadow-check hit, dry-run listing, dock migration ask-and-seed; mutation checks recorded in notes.
- [ ] Acceptance: after running monitor-profiles.sh set-layout `git status --porcelain` is empty, and the saved choice survives a repeated install pass (test asserts the published target keeps the override content).
- [ ] make lint and ./tests/run.sh override control-center green.

Facts:
- Consultation verdict D1/D2 (relayed 2026-12-27): flat overrides/ under the state dir, read-time resolver for all consumers, atomic publish.
- External review (relayed 2026-12-27): migration folds into the surface tickets; shared rules (never overwrite, confirm before restore) and the shadow-check live in the helper here; the uninstall check lands here and in each surface with a published target.
- lib/dock.sh copies hosts/<host>/monitor-profiles.conf over the live ~/.config/hypr/monitor-profiles.conf — today the dock choice is clobbered on the next install.
- State dir is ${XDG_STATE_HOME:-~/.local/state}/dotfiles (install.sh).
- User decision 2026-12-27 (Q7): names are overrides/, override_source, override_edit, override_publish; hyprland-gui.lua keeps HyprMod's own path.
- HyprMod write scope verified (hyprmod 0.7.0 a791fa0, hyprland-config 0.9.22): monitors/workspaces emit hl.monitor/hl.workspace_rule; cursor emits env lines; input emits only global input:* keys (no device: keys); monitor-profiles.conf is shell-only for the hotplug watcher — Hyprland never reads it.
