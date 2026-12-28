# Remove snow, recorder and idle-tune fallback chains

Clean up the seasonal overlay, recorder audio setup and idle service helpers
while keeping their primary behavior.

- [ ] `modules/hyprsnow/.local/bin/snow.sh`: keep `hyprsnow_bin`'s
  `$REAL_HOME/.local/bin/hyprsnow` → PATH fallback unchanged (it handles a
  stale AUR binary and is covered by `tests/hyprsnow.sh`). Remove only the
  `setsid` → `nohup` and `pkill` → PID `kill` fallbacks. Keep
  `warn_old_hyprsnow` and the `lib/modules.sh` hyprsnow/spicetify checks
  unchanged.
- [ ] `modules/recorder/.local/bin/record.sh`: keep `xdg-user-dir VIDEOS` →
  `$HOME/Videos`. Remove degraded audio fallbacks: a missing `pactl` is an
  error (no `-a` silent video-only mode); invalid/empty sink selection is an
  error; failure to create the combined null-sink/loopback fails the start
  instead of recording system audio only; remove the `start` retry that changes
  `both` to `system`. Preserve working region/window/monitor recording and
  stop/toggle/status behavior.
- [ ] `modules/idle/.local/bin/idle-tune.sh`: keep the `configure` command and
  its primary `gum` prompt; remove only the whiptail/dialog/plain-read
  `ask_value` fallback ladder (gum is installed by bootstrap). Manage
  `hypridle.service` via systemd only: remove direct unit-less
  `pkill`/`setsid`/`exec hypridle` fallbacks from `reload_hypridle`,
  `disable_unit`, `set_enabled` and `run_manual_guard`; a missing service unit
  is a clear error/status, not a direct daemon launch. Keep
  rendering/validation/marker/watch semantics.
- [ ] Tests: update `tests/hyprsnow.sh`, `tests/record.sh`, `tests/idle.sh`;
  add failure-path cases for missing `pactl`/failed combine and missing
  `hypridle.service` where feasible, and remove direct-fallback assertions.
  Prove changed tests with mutation checks in notes.
- [ ] `make lint` and `./tests/run.sh hyprsnow record idle` green.

Facts:
- Inventory items 36, 37, 38; items 52, 53, 59 remain kept. `hyprsnow_bin`
  PATH handling is kept because the stale AUR binary path is reachable; the
  idle-tune direct service fallback is removed (the systemd user unit is the
  only supported idle lifecycle).
- Control center calls `idle-tune.sh toggle`, `set`, `status`; keep `configure`
  working with gum and grep all callers before touching `ask_value`.
- Task 252 has unrelated edits in `modules/hyprsnow/.local/bin/snow.sh`; do not
  overwrite or stage them.
