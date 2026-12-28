# Redirect mouse input overrides to the file override layer

mouse-tune and the focus-follow-mouse persist write overrides instead of hosts/<host>/input.lua.

Blocked by: 216 (helper).

- [ ] mouse-tune.sh target_file()/save_state redirect to override_write input.lua; after a save, override_publish to the live ~/.config/hypr/input.lua.
- [ ] control-center focus_mouse_persist writes override_write instead of $ROOT/hosts/$host/input.lua, then publishes live.
- [ ] lib/install.sh hosts input.lua copy consumes override_source input.lua.
- [ ] Migration: seed the override from uncommitted hosts/<host>/input.lua changes (diff against HEAD); confirm before restoring any repo file.
- [ ] Shadow warning via the helper's shadow-check: global input:* keys in hyprland-gui.lua → warn that the change will be masked (per-device hl.device overrides are never written by HyprMod — verified); never edit the foreign file.
- [ ] Acceptance: after each writer runs `git status --porcelain` is empty, and the saved choice survives a repeated install pass.
- [ ] Tests: repo-clean after both writers, choice survives a second install pass, dry-run shows the winning source; mutation checks recorded in notes.
- [ ] make lint and ./tests/run.sh override mouse-sensitivity control-center green.

Facts:
- mouse-tune.sh target_file() writes hosts/<host>/input.lua through the stow symlink when a repo is detected; save_state rewrites a managed block in it.
- dotfiles-control-center focus_mouse_persist writes the repo hosts file and the live copy through one helper call.
- Consultation verdict D3 (relayed 2026-12-27): all listed writers redirect; hosts/ stays the pure fallback.
- External review (relayed 2026-12-27): this surface carries its own migration and shadow-check criteria.

---
date: 2026-12-28
notes: worktree: /home/dill/Projects/dill-do-ts-file-override-input; branch: task/file-override-input
