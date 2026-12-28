# Settings: Display & Sound section

Monitors, display brightness, layout, night light, sound and recording live
in one section with live state labels and no leftover duplicates.

**Status:** ready-for-agent

Blocked by: 235 (needs the settings shell and action registry).

- [ ] Display & Sound lists Monitors, Display (DDC brightness), Monitor
  layout, Night light, Sound and Recording with their existing
  hardware/command gating (DDC cache probe, laptop-only Monitors, record.sh,
  etc.).
- [ ] Rows show live state where meaningful (night light on/off, output or
  other existing state readers); night light's on/off switch lives only in
  Modules once 239 lands — this section's page keeps its detailed
  settings/status.
- [ ] Remove these rows from the old Configuration/Menu pages so each has
  one home; no duplicate toggle remains.
- [ ] Tests cover section rows, gating, state labels and absence of
  duplicates anchored after the pipe (task 181 gotcha); mutation check in
  notes; make lint and matching tests green.

Facts:
- Spec: `.tasks/todo/234-unified-settings-and-installer-spec.md`.
- Existing pages: `monitors_page`, `display_page`, `monitor_layout_page`,
  `nightlight_page`, `sound_page`, `record_page` in
  `modules/control-center/.local/bin/dotfiles-control-center`.
- Never write repository files from Settings; monitor/workspace writers are
  tracked by tasks 215-221.
