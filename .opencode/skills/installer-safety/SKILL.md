---
name: installer-safety
description: Change the installer, stow linking, snapshot journaling in lib/snapshot.sh, restore/uninstall, override layer, or /etc stage safely, preserving reversible backups and keeping tests on temp homes.
---

Read the ADR that owns the area before editing (`docs/adr/0003-stow-symlink-install-model.md`, `0008-installer-safety-model.md`, `0009-stubbed-test-convention.md`, `0011-file-override.md`); `docs/architecture.md` maps the flow.

- Tests pin a temp `HOME`/XDG/state tree and stub system tools: `tests/install-dry-run.sh` shows the dry-run fixture, `tests/snapshot.sh` and `tests/restore.sh` the journal and undo cases.
- Run the installer-specific tests (`./tests/run.sh snapshot`, `restore`, `override`, `stow-link`, `system-files`, `uninstall`, and so on); for render-path edits, prove renders are unchanged with the render-behavior recipe in `tests/AGENTS.md`.
- If you change the hardcoded-home regex in `hooks/pre-commit`, update the mirror in `scripts/audit.sh` (and vice versa): the copies must stay in sync.
