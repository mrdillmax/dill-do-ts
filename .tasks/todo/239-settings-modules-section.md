# Settings: Modules section and canonical module toggles

Every module's on/off switch lives once in Modules; detail pages only show
state and configure the module.

**Status:** ready-for-agent

Blocked by: 235 (needs the settings shell and action registry), 238
(removes the duplicate switches from Desktop pages).

- [ ] Modules lists every module toggle exactly once: OSD, emoji picker,
  recorder, startup lock, lid handling, battery alerts, RAM cache,
  automounting, workspace variant (plus winter snow and any other current
  feature toggle), mapped to the existing helpers — state-file markers,
  systemd user units, workspace plugin symlink. No new state store.
- [ ] Each row shows its live on/off state; flipping keeps the Modules page
  open and refreshes the label; unavailable modules stay hidden with the
  same guards as today.
- [ ] Remove enable/disable entries from detail pages (Winter snow, Idle,
  Night light, etc.) and any other section; detail pages show read-only
  state instead.
- [ ] Tests cover each toggle through the stubbed helper, state labels,
  idempotence where covered today, and duplicate absence anchored after the
  pipe; mutation check in notes; make lint and matching tests green.

Facts:
- Spec: `.tasks/todo/234-unified-settings-and-installer-spec.md`.
- Existing toggles: `features_page`, `feature_label`, `feature_flip`,
  `snow_toggle`, `idle_toggle`, `nightlight_toggle`, `notifications_toggle`,
  `gamemode_label`, `float_label`, `service_toggle`, `guarded_toggle`,
  `workspaces_variant_toggle` in
  `modules/control-center/.local/bin/dotfiles-control-center`.
- Canonical-home rule: Modules owns module on/off; the module's section page
  owns its detailed settings.
