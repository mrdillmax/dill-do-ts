# Remove the control-center Keybinds page

HyprMod owns keybind viewing and editing, so drop the Keybinds page and every entry that opens it from control-center while keeping the binds-cheatsheet.sh CLI.

- [ ] Remove `keybinds_page` and every `Keybinds` entry that routes to it from `modules/control-center/.local/bin/dotfiles-control-center` (grep `keybinds_page` and `Keybinds`: main menu, configuration page, action-name mapping); delete helpers left without callers.
- [ ] Keep `binds-cheatsheet.sh` and its CLI modes (`--broken`, `--rofi`, etc.) intact; the Menu page's HyprMod row and `hyprmod_launch` stay.
- [ ] Tests: update `tests/control-center.sh` (drop the `keybinds_page` scenarios, assert the Keybinds entries are absent from the menu and configuration page); mutation check in notes.
- [ ] `make lint` and `./tests/run.sh control-center binds-broken` green.

Facts:
- User decision 2026-12-28 (task 213 live check): the read-only page left by 213 is redundant because HyprMod covers it; remove the page itself.
- `tests/control-center.sh` exercises `keybinds_page` directly and the Configuration Keybinds row; `tests/binds-broken.sh` covers the script CLI, not the page.
- Task 238 (Desktop settings) currently expects a Desktop Keybinds row pointing at this page; adjust that scope when this lands.
