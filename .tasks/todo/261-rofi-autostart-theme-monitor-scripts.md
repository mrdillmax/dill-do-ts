# Use rofi, dunstify and primary tools in desktop helper scripts

Remove picker/notification/socket fallbacks in the rofi/autostart/theme/
monitor helper scripts and drop the autostart hook guard.

- [ ] `modules/autostart/.local/bin/autostart.sh`: notifications use
  `dunstify` only (remove `notify-send`/stderr printf fallback); terminal
  prompts use `kitty` only (remove `x-terminal-emulator`/notify); all pickers
  (`ask_line`, `choose_line`, `choose_program`) use `rofi` only (remove gum,
  whiptail, dialog and plain-read chains; remove the fzf→choose_line fallback).
  Keep noninteractive `list`/`run`/`toggle`/migrate commands working without
  rofi. Detached launch uses `setsid` only (remove direct launch fallback).
- [ ] `modules/theme-menu/.local/bin/theme-menu.sh`: `menu_choose` and
  `prompt_path` use `rofi` only; remove gum, whiptail, dialog and plain-read
  alternatives and update the header comment. Ticket 265 removes the separate
  `wallpaper.path`/`colors.lua` fallback and sync.
- [ ] `modules/rofi/.local/bin/dunst-history.sh`: `show_message` uses
  `rofi -e` only; remove the `printf`/stdout fallback and fail clearly when
  rofi is unavailable.
- [ ] `modules/control-center/.local/bin/dotfiles-monitor-layout.sh`: notify
  uses `dunstify` only; remove `notify-send` and stdout fallbacks. Keep the
  existing setsid/watchdog flow.
- [ ] `modules/monitor-profiles/.local/bin/monitor-profiles.sh`: `watch` uses
  `${XDG_RUNTIME_DIR}/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock` only;
  remove `/run/user/...` and `/tmp/hypr` fallbacks and report a clear missing
  runtime/socket error.
- [ ] `modules/hypr/.config/hypr/autostart.lua`: call `autostart.sh run`
  directly without `command -v autostart.sh` guard.
- [ ] Tests: update `tests/autostart.sh`, `tests/monitor-profiles.sh`,
  `tests/hypr-load-order.sh`, `tests/control-center.sh` and rofi/theme tests as
  needed; assert absent fallback strings and primary tool calls. Mutation
  checks in notes.
- [ ] `make lint` and matching tests green.

Facts:
- Inventory items 39-48; item 44 wallpaper migration is removed in ticket 265.
- `tests/autostart.sh` documents the setsid background launch; adjust the
  comment/behavior assertions but keep migration tests.
- Monitor-layout notification test stubs dunstify; keep tests isolated from
  the host.
