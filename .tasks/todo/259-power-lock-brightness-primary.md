# Use primary tools in power, lock and brightness scripts

Remove fallback branches from the power menu, lock screen and brightness
helpers; keep the hardware brightness backends.

- [ ] `modules/rofi/.local/bin/powermenu.sh`: remove both fallback branches:
  the direct non-uwsm `hyprshutdown` branch and the
  `systemctl poweroff`/`systemctl reboot` branch when `hyprshutdown` is
  missing. `hyprshutdown` is installed by the default `hyprtools` module
  (`PACKAGES=(hyprshutdown)`) and uwsm is the supported session; keep the
  single systemd-scope `hyprshutdown` path and the rofi confirmation flow.
- [ ] `modules/hypr/.local/bin/lock-screen.sh`: use `hyprlock` only in
  `run_locker`; remove `swaylock`, `loginctl lock-session` (including the
  idle-loop guard) and `notify-send` fallbacks. If `hyprlock` is missing, print
  a clear stderr error and return non-zero. Update the header comment.
- [ ] `modules/hypr/.local/bin/brightness-adjust.sh`: resolve
  `panel-brightness.sh` only as a sibling in the same directory
  (`${BASH_SOURCE[0]%/*}/panel-brightness.sh`); remove the PATH lookup and
  report a missing sibling instead of exiting silently.
- [ ] `modules/idle/.local/bin/idle-dim.sh`: resolve `panel-brightness.sh` only
  as a sibling in the same installed directory; remove the neighbor-module
  relative path and PATH fallback. Update `find_panel` comment/callers; keep
  dim/restore marker behavior.
- [ ] Keep `panel-brightness.sh`'s internal-backlight vs DDC/CI hardware
  backends unchanged.
- [ ] Tests: update `tests/hyprtools.sh` (powermenu/lock), `tests/idle.sh`,
  `tests/panel-brightness.sh` and other affected tests to run the scripts from
  an installed-like temp directory containing both `idle-dim.sh` and
  `panel-brightness.sh`; assert the removed fallbacks are gone. Mutation checks
  in notes.
- [ ] `make lint` and matching power/lock/idle/brightness tests green.

Facts:
- Inventory items 30-35 (keep item 33 hardware backends).
- `hyprtools/module.conf` lists `PACKAGES=(hyprshutdown)` and modules install
  by default, so `hyprshutdown` is guaranteed in the supported install.
- In the installed tree both `idle-dim.sh` and `panel-brightness.sh` are
  stowed into `~/.local/bin`; repo-tree tests currently rely on the neighbor
  module path and must model the installed layout.
- Do not change `lock-screen.sh` resume/DPMS/suspend behavior beyond the locker
  selection; keep `tests/hyprtools.sh` powermenu expectations green.
