# Remove HyprMod from the installer Maintenance menu

HyprMod is launched from the control-center Menu row, so drop the duplicate launcher from the installer's maintenance menu.

- [ ] Remove the guarded `hyprmod` row from `menu_items_for maintenance` and its `hyprmod` dispatch arm in `lib/menu.sh`; delete `menu_run_app` if no caller remains (grep first).
- [ ] Tests: replace the `tests/menu.sh` HyprMod maintenance scenarios with an absence assertion for the row and action; mutation check in notes.
- [ ] `make lint` and `./tests/run.sh menu` green.

Facts:
- User decision 2026-12-28 (task 213 live check): the maintenance entry added by 213 is unnecessary; the control-center Menu row is the launcher.
- Task 241 (installer wizard Maintenance hub) lists HyprMod among its hub items; adjust that scope when this lands.
- `menu_run_app` in `lib/menu.sh` had the hyprmod dispatch as its only caller when this task was written; verify with grep.
