# Add hyprmod and lua catalog entries

Two Catalog entries so the installer always installs HyprMod and the Lua interpreter it needs.

- [ ] Catalog row for hyprmod: category Hyprland, role pkg, default yes, host/gpu any, aur yes, description naming the settings app and its user-overlay role (column order per packages/catalog.tsv header; the hyprsunset row is the AUR format precedent).
- [ ] Catalog row for lua: default yes, aur no, description "Lua interpreter HyprMod reads/writes Lua configs with (not an AUR dep of hyprmod)"; category matching neighboring system rows.
- [ ] ./tests/run.sh catalog and install-dry-run green; mutation check on the new rows (break one, expect red, restore, green) recorded in the task notes.
- [ ] make lint green.

Facts:
- hyprmod AUR 0.7.0-1 depends on gtk4, libadwaita, python, python-gobject, python-hyprland-{config,monitors,schema,socket,state}; lua is not among them (upstream README) — hence the separate row.
- User decision 2026-12-27: always installed (default yes), like the nwg-look and pavucontrol rows.
- tests/catalog.sh pins the 8-column format and the aur marker values.
