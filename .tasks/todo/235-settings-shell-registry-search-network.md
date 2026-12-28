# Settings shell: action registry, six sections, Search and Network

Settings becomes one rofi menu with six root sections and a flat Search over
every action; Network (Wi-Fi, Bluetooth) is the tracer slice on the shared
registry.

**Status:** ready-for-agent

Blocked by: 225 (shared rofi theme; same files and tests).

- [ ] Root menu titled `Settings` lists exactly six sections in order:
  Network, Display & Sound, Appearance, Desktop, Modules, System. Old
  top-level tabs (Docs, Menu, Features, Style, Configuration, Configs,
  Install, Uninstall, Update, Power) disappear from the root; each section
  opens a page whose rows come from the shared registry and route to the
  existing actions/pages until later tickets finish that section.
- [ ] One registry describes each leaf action once: label, icon, live state
  reader, handler, section path. Section pages and `Search settings…` render
  from it; Search opens a flat list of every leaf with its
  `Section › Page › Action` path and choosing a row runs its handler or
  opens its page.
- [ ] Network section: Wi-Fi and Bluetooth pages with their hardware gating
  and operations unchanged; `dotfiles-control-center --wifi` /
  `--bluetooth` and the waybar clicks open those pages directly.
- [ ] Rows show current state; toggles keep the page loop and refresh labels
  in place; Esc returns one level up.
- [ ] Tests in tests/control-center.sh and tests/control-center-rofi.sh cover
  root sections, routing, Search results and dispatch, state labels and the
  two deep links; mutation check recorded in notes; make lint and matching
  tests green.

Facts:
- Spec: `.tasks/todo/234-unified-settings-and-installer-spec.md`.
- Current root/pages: `control_center_pages` / `main_menu`,
  `pick_icon`, `rofi_index` in
  `modules/control-center/.local/bin/dotfiles-control-center`; deep links in
  `control_center_main`.
- Settings never write repository files; keep state in module helpers/state
  files (ADR 0010/0011).
- HyprMod owns Hyprland options, keybinds and cursor: Settings only launches
  it, never duplicates its controls.
- Thin rofi shell over existing helpers so a future Quickshell UI can reuse
  the logic.
