# Use primary desktop tools in installer helpers

Remove terminal, waybar and i2c-group fallback branches from `lib/install.sh`
while preserving normal installation.

- [ ] `selected_terminal`: return `kitty` only (when the kitty module is
  selected or the binary exists); remove the foot/ghostty/alacritty/wezterm
  fallback loop and unused `terminal_service_for` branches. If kitty is not
  available, leave a clear warning/error instead of picking another terminal.
- [ ] `restart_waybar`: launch through `uwsm app -- waybar` only; remove the
  direct `waybar` fallback and report a clear error when `uwsm` is unavailable
  instead of starting waybar outside uwsm. Keep the existing stop-wait guard
  and config/style arguments.
- [ ] `ensure_i2c_group`: add the invoking user to `i2c` using the installer's
  normal privilege path (dry-run prints `usermod -aG i2c ...`); remove the
  separate root/sudo/warning-only fallback branch that leaves DDC/CI broken.
  Failure must be visible to the caller.
- [ ] Tests: add/update coverage for `selected_terminal`, `restart_waybar` and
  `ensure_i2c_group` in the existing installer/lib tests, asserting no
  alternate terminals or direct waybar launch are used. Mutation checks in
  notes.
- [ ] `make lint` and matching `./tests/run.sh install-...` tests green.

Facts:
- Inventory items 60, 61, 62.
- `select_terminal` call site in `install_selected_modules` currently warns
  when no terminal is found; keep the empty `TERMINAL_SERVICE` behavior only if
  it remains a clear warning, not a fallback to another terminal.
- Task 244 also edits `lib/install.sh`; coordinate so unrelated changes are not
  overwritten.
- Keep `ddcutil`/brightness hardware backends and existing snapshot safety
  untouched.
