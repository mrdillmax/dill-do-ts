# Settings: System section and retire old tabs

System gathers updates, disks, power, packages, app configs, info, docs and
installer shortcuts; the old top-level page list and dead code are removed.

**Status:** ready-for-agent

Blocked by: 235, 236, 237, 238, 239 (all sections must be migrated first).

- [ ] System lists Updates, Disks, Power/battery, Packages, Configs, System
  info, Docs and Installer/Uninstall rows wired to the existing actions and
  pages (keep hardware/command guards and background update check).
- [ ] After all sections are live, delete the old top-level page list (`control_center_pages`/ten-tab root) and any old page/helper left without a
  caller; grep before deleting. `--list-actions` reports the six Settings
  sections (plus the Search entry if listed).
- [ ] No path in the menu still opens an old tab or an empty wrapper; every
  old feature is reachable through exactly one section.
- [ ] Tests cover System rows, routing, `--list-actions`, absence of the old
  tab names, and a smoke pass over every section's rows; mutation check in
  notes; make lint and matching tests green.

Facts:
- Spec: `.tasks/todo/234-unified-settings-and-installer-spec.md`.
- Existing pages: `docs_page`, `install_page`, `uninstall_page`,
  `update_page`, `power_page`, `disks_page`, `configs_page`,
  `app_config_page`, system info script in
  `modules/control-center/.local/bin/dotfiles-control-center`.
- Existing tests to extend: tests/control-center.sh,
  tests/control-center-rofi.sh; old tab assertions may be rewritten, not
  deleted silently (record why in notes).
