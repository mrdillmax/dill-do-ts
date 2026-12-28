# Make Waybar updates and OSD use primary tools only

Harden the update indicator around one update-check path and `yay` only, make
OSD required, and remove OSD click fallbacks in the waybar config.

- [ ] `modules/waybar/.local/bin/waybar-update.sh`: find
  `dotfiles-update-check.sh` only via `DOTFILES_UPDATE_CHECK` or next to the
  script; remove the PATH fallback and report a clear error if the helper is
  missing.
- [ ] `waybar-update.sh --click`: use `yay` with `AUR_GPG_FLAGS` only; remove
  `paru` and the `sudo pacman -Syu` fallback; missing `yay` prints a clear
  error in the terminal instead of silently choosing another updater.
- [ ] `waybar-update.sh --refresh`: remove the silent `aur=0` fallback when
  `yay` is missing; fail/report a clear error and do not write a misleading
  successful cache when `yay` is absent.
- [ ] `modules/waybar/.config/waybar/config.jsonc`: `custom/units` on-click uses
  `dunstify` only (no `notify-send`); mpris clicks use `swayosd-client
  --playerctl ...` only (no `playerctl` fallback); `pulseaudio#output` and
  `pulseaudio#input` clicks/scrolls use `swayosd-client` only (no `wpctl`
  fallback); `custom/mic` on-click uses `pactl` only (no `wpctl` fallback).
  Update the surrounding comments.
- [ ] OSD is required: remove `OPTIONAL=1` from `modules/osd/module.conf`,
  update `docs/modules.md` (or regenerate it with the module-doc script) so
  osd is not marked optional, and update `tests/optional-modules.sh` to assert
  osd is required while keeping other optional modules unchanged.
- [ ] Tests: update `tests/waybar-update.sh`, `tests/waybar-osd.sh`,
  `tests/waybar-monitor.sh`, `tests/optional-modules.sh`; add assertions that
  removed fallback strings are absent and primary commands are present; prove
  changed tests with mutation checks in notes.
- [ ] `make lint` and `./tests/run.sh waybar-update waybar-osd waybar-monitor
  optional-modules` green.

Facts:
- Inventory items 20-27 and OSD `OPTIONAL=1`.
- User decision: OSD/swayosd is not optional; repo configs imply a required
  package. Do not remove optional flags from other modules.
- Task 248 may split `config.jsonc`; apply the same command changes to the
  resulting file(s) if it lands first.
- Keep `custom/dunst` paused-state default and `waybar-mic.sh`'s empty state
  when `pactl` is unavailable (items 28-29).
