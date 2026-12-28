# Move the TUI fallback ladder into bootstrap

The gum → whiptail → dialog → plain ladder is only needed before `gum` exists.
Move it into `bootstrap.sh`, make `lib/tui.sh` gum-only, and leave doctor's
reachable plain fallback unchanged.

- [ ] `bootstrap.sh`: remove the `if [[ -r $ROOT/lib/tui.sh ]]` source branch
  and the conditional embedded fallback. Define the local `tui_confirm`
  unconditionally with the pre-gum ladder: `ASSUME_YES` auto-confirms; on a
  TTY use `gum confirm` when available, otherwise `whiptail`/`dialog` when
  available, otherwise plain `read` with the supplied default; without a TTY
  decline. Bootstrap must not depend on `lib/tui.sh`.
- [ ] `lib/tui.sh`: remove the fallback backend ladder (gum → whiptail →
  dialog → plain) and its `tui_has_whiptail`/`tui_has_dialog`/
  `tui_dialog_tool` helpers. Use `gum` only for `tui_confirm`, `tui_input`,
  `tui_radio_index` and `tui_checklist_indexes`, and fail with a clear error if
  `gum` is missing. Keep the prompt globals, `ASSUME_YES`/non-TTY behavior for
  confirm and the UTF-8/ASCII symbol helpers (`tui_symbol`, `tui_legend`,
  `tui_header` gum branch) as used by the installer. `lib/tui.sh` is only used
  after bootstrap has installed `gum`.
- [ ] Leave `scripts/doctor.sh`'s gum/non-TTY plain rendering fallback and
  `--json` behavior unchanged: it is reachable from non-TTY/script runs and
  removing it would change behavior. Do not add a TTY/gum-only error path.
- [ ] Tests: update `tests/bootstrap.sh` to run bootstrap with its local TUI
  (no fake `lib/tui.sh`), cover TTY/assume-yes/non-TTY confirmation paths and
  whiptail/dialog stubs; update tests that source `lib/tui.sh`
  (`tests/packages.sh`, `tests/menu.sh`, `tests/restore.sh`,
  `tests/snapshot.sh`, `tests/install-e2e.sh`, `tests/install-hyprsnow.sh`,
  `tests/install-dry-run.sh`) to stub `gum` or provide the gum expectations,
  and assert whiptail/dialog/plain branches are absent from `lib/tui.sh`.
  Keep doctor tests passing unchanged. Prove changed tests with mutation checks
  in notes.
- [ ] `make lint` and matching bootstrap/doctor/install/menu tests green.

Facts:
- Inventory items 49 and 50; keep item 69 (`scripts/doctor.sh` plain fallback).
- User decision: TTY fallback is needed only in bootstrap; after bootstrap
  `gum` exists and `lib/tui.sh` must not carry dead backends.
- Task 226 (installer TUI styling), 234 and 241 previously expected the
  `lib/tui.sh` whiptail/dialog/plain backends. That is superseded: do not
  re-add them; those tasks should use the autonomous bootstrap/TUI entry.
- Bootstrap runs `scripts/doctor.sh` after packages (including `gum`) are
  installed; `--dry-run` only prints the doctor command.
