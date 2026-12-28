# Document unified Settings and the installer wizard

User and contributor docs describe the six Settings sections, Search, the
HyprMod boundary and the step-by-step installer.

**Status:** ready-for-agent

Blocked by: 240, 241 (document the shipped behaviour, not the plan).

- [ ] README.md and README.uk.md: replace the ten-tab Control Center wording
  with the six Settings sections, Search settings, HyprMod launch boundary
  and the `./install.sh` TUI wizard, keeping both languages in sync.
- [ ] docs/architecture.md: update the install-flow and module/entry-point
  description for the wizard and the Settings registry/thin rofi shell;
  mention the `--dry-run` headless contract and `lib/tui.sh` backends.
- [ ] docs/modules.md source (`modules/control-center/module.conf`
  DESCRIPTION) updated if the module role changed, then regenerate the doc
  with scripts/modules-doc.sh.
- [ ] No old tab names (Features/Style/Configuration/Configs as top-level
  tabs) remain in user-facing docs; verify with grep.
- [ ] make lint and tests/bootstrap-docs.sh green; note any doc test run in
  notes.

Facts:
- Spec: `.tasks/todo/234-unified-settings-and-installer-spec.md`.
- ADR: docs/adr/0014-unified-rofi-settings-and-tui-installer.md.
- Docs entry map: docs/AGENTS.md; module docs are generated, never hand
  edit docs/modules.md.
