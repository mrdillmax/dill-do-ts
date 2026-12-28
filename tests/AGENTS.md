# Shell test suite

Run everything with `./tests/run.sh` (or `make test`); pass file patterns to
run a subset: `./tests/run.sh nightlight`. Each file runs standalone:
`bash tests/<name>.sh`.

## Conventions

- Every test builds a temporary `$HOME`/XDG tree (`mktemp -d`, cleaned by an
  EXIT trap) and stubs system tools: write executables into `$work/bin`,
  prepend it to `PATH`, log invocations to a file, and assert against the
  log. Full pattern: `tests/gamemode.sh`; `tests/audit-units.sh` runs
  `scripts/audit.sh` this way.
- `tests/run.sh` exports `HOME` and the XDG config/state/data/cache dirs into
  a throwaway tree for the whole run, so a test that forgets its own pin
  leaks there, not the live `$HOME`. Standalone `bash tests/<name>.sh` has no
  such backstop.
- Live-probe exception: installed-plugin mechanisms cannot be stubbed —
  `tests/qt-theme.sh` launches the real Qt stack offscreen with a guard skip
  and pins both `HOME` and `XDG_CONFIG_HOME` (HOME alone does not redirect
  the Qt config read).
- Prove the stub fired: assert the stub consumed its answers (queue file
  empty) or its header appears in captured output — a stub that never ran
  makes the check pass vacuously (task 133: a queue the `choose()` stub never
  read).
- To test a function from a module's bin script, source the script; guard its
  dispatcher with `if [[ ${BASH_SOURCE[0]} == "$0" ]]` (pattern:
  `tests/battery.sh` + `battery-alert.sh`) — add the guard when missing.
- Stubs answer in the real tool's format, not the script's assumption; take
  it from the tool's source or docs, not existing stubs. Hyprland 0.57
  `hyprctl getoption` answers two lines (`int: N` plus `set: ...`).
- Scripts under test expose state via an overridable dir (e.g. `STATE_DIR`,
  as used by nightlight); point it at a temp dir instead of touching live
  `$HOME`.
- Point XDG dirs at the temp tree; copy a repo file into it when the test
  needs the real one, so write paths in the script cannot dirty the repo.
- Never touch the live Wayland session or real configs; a test needing a
  compositor starts a private one, never the host's.
- Fixture home paths use a synthetic username (`/home/testuser/...`), never
  the live one: root AGENTS.md hard rule 2 keeps user-home paths out of
  commits, and scanners skip `tests/` without waiving it.
- Guard optional interpreters with `command -v`: record a pass and skip when
  missing.
- Installer dry-run smoke: `tests/install-dry-run.sh` runs `install.sh
  --dry-run` headless (env -i; stubs `Hyprland --version-json`, `hyprctl
  monitors -j`, `pacman -Qq`, `getent`); reuse its fixture instead of
  hand-rolling stubs.
- Render behavior checks (prove a render-path change is behavior-neutral):
  source `lib/common.sh` + `lib/install.sh` in a `set -u` subshell, export
  every global `render_template` substitutes (list: `tests/stow-link.sh`),
  stub `firefox_profile_dir` for `@FIREFOX_PROFILE_DIR@` templates, and
  `cmp` old-lib (`git show HEAD:lib/install.sh`) vs. new-lib renders. Keep
  one `REAL_HOME` for both: `@HOME@` lands in rendered text.

## Mutation checks

When adding or changing a test, use the `mutation-check` skill.

## Compositor and GUI tests

When running or diagnosing a private compositor or GUI test, use the
`compositor-tests` skill.

## Gotchas

Shell and test gotchas, plus shellcheck fixes: `docs/agents/shell-gotchas.md`.
