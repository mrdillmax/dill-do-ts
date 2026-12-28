# Installer wizard: guided setup and maintenance hub

`./install.sh` becomes a full-screen TUI wizard that drives the existing lib
stages step by step, with progress, summary, Back/Next and a Maintenance hub.

**Status:** ready-for-agent

Blocked by: 226 (TUI styling baseline for lib/tui.sh and the menu).

- [ ] `./install.sh` keeps only `--dry-run`/`--help` on the CLI and opens the
  wizard in a terminal; welcome screen shows host, GPU profile, monitor count
  and CPU level (`menu_summary` data) plus dry-run state.
- [ ] First-time setup runs as ordered steps Profile → Packages →
  Configuration files → System → Kernel → Finish, with Back/Next/Cancel,
  calling the existing `lib/` stage actions in-process (no install.sh child,
  no flag translation). The finish screen summarizes steps run/results,
  backup directory and log file.
- [ ] Progress/status is visible while a step runs; a failed step returns to
  the wizard with a warning and leaves the menu usable.
- [ ] Maintenance hub in the same UI offers Doctor, DNS check, Restore, Sync,
  Remove modules, Uninstall, Git hooks and HyprMod (only when installed);
  the old flat main menu is gone and existing action dispatch stays in
  process.
- [ ] A visible dry-run toggle forwards `--dry-run` to steps and helper
  scripts; non-interactive `./install.sh --dry-run` keeps its current
  headless output/exit; whiptail/dialog/plain fallbacks stay usable.
- [ ] Tests in tests/menu.sh and tests/install-dry-run.sh cover wizard step
  order/navigation, Back/Next, failure return, dry-run forwarding, summary
  paths and maintenance dispatch with stubbed TUI; mutation check in notes;
  make lint and matching tests green.

Facts:
- Spec: `.tasks/todo/234-unified-settings-and-installer-spec.md`.
- Existing engine: `lib/menu.sh` (menu actions, `menu_loop`, `run_setup`
  helper calls), `lib/install.sh` (`run_setup`, stage functions), `lib/tui.sh`
  (gum/whiptail/dialog/plain ladder), `install.sh` (CLI entry), `bootstrap.sh`
  (opens install.sh).
- Task 226 supplies the DESIGN.md installer TUI styling; reuse its
  headers/status rows rather than inventing another look.
- No new GUI toolkit or Python app; no repository writes from runtime
  actions beyond existing installers.

---
date: 2026-12-28
notes: Scope update 2026-12-28: task 244 removes HyprMod from the current maintenance menu (duplicate of control-center Menu), so drop HyprMod from the Maintenance hub items in this wizard.
