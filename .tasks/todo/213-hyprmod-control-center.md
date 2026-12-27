# Move bind editing to HyprMod and flag duplicate combos

One bind editor (HyprMod), read-only cheatsheet diagnostics, and a HyprMod launcher in the menus.

- [ ] Remove the "Edit a bind" and "Delete a bind" entries from keybinds_page in modules/control-center/.local/bin/dotfiles-control-center, keeping View binds / Check broken binds / Free key combinations; drop edit_bind_page if no other caller remains (grep first).
- [ ] Add duplicate-combo detection to binds-cheatsheet.sh --broken: combos bound more than once across the base bind files and the overlay (hyprland-gui.lua), reporting both sources — catches a repo bind added after an overlay bind without unbind (both fire).
- [ ] Add a HyprMod launcher guarded by have hyprmod: entry in lib/menu.sh (menu_items_for) and the control-center main menu, following the nightlight/osd app-entry pattern.
- [ ] Tests: extend tests/control-center.sh (absence checks anchored after the pipe per the task 181 gotcha) and cover duplicate detection with a stubbed fixture; mutation checks recorded in notes.
- [ ] make lint and matching tests green.

Facts:
- User decision 2026-12-27 (Q1b/Q6a): HyprMod replaces control-center keybind editing; accepted losses — no bind delete/disable in HyprMod (workaround: override the combo with a no-op exec), callback binds read-only there.
- The cheatsheet edits repo files in place with "Added by binds-cheatsheet" markers; after this change it stays read-only except the new duplicate report.
- Restarting HyprMod after git pull/install.sh keeps its view of base binds fresh (documented in ticket 214).
