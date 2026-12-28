# Redirect monitor/workspace presets to the file override layer

The workspaces editor and the monitor-layout watchdog write overrides; rollback undoes only its own trial change.

Blocked by: 216 (helper).

- [ ] control-center ws_write_preset writes override_write monitors.conf.sh and republishes through the render path.
- [ ] lib/monitors.sh render consumes override_source monitors.conf.sh (repo_host_conf callers).
- [ ] dotfiles-monitor-layout.sh: a trial change seeds an override; restore_previous deletes the override when none existed before the trial (instead of copying the base back), otherwise restores the previous override state.
- [ ] Migration: seed the override from uncommitted hosts/<host>/monitors.conf.sh changes; confirm before restoring any repo file.
- [ ] Shadow warning via the helper's shadow-check for hl.monitor (per owned output) and hl.workspace_rule keys in hyprland-gui.lua; never edit the foreign file.
- [ ] Acceptance: after the editor and the watchdog run `git status --porcelain` is empty, and the saved choice survives a repeated install pass.
- [ ] Tests: repo-clean after both writers, rollback-deletes-override case, choice survives a second install pass; mutation checks recorded in notes.
- [ ] make lint and ./tests/run.sh override control-center green.

Facts:
- dotfiles-monitor-layout.sh restore_previous writes the repo file directly (install -m 0644 / rm -f) — today a rollback dirties the tree.
- ws_write_preset sed-patches hosts/<host>/monitors.conf.sh then re-renders (dotfiles-control-center).
- Consultation verdict D3 + notes (relayed 2026-12-27): watchdog rollback deletes a pre-trial-absent override; an override appears only after an explicit user change.
- External review (relayed 2026-12-27): this surface carries its own migration and shadow-check criteria.
