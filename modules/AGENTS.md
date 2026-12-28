# Modules

Search module trees with `find` or `ls -a`: `$HOME` files sit behind
dot-directories (`.local`, `.config`) that the glob tool skips.

## module.conf

Keys: `DESCRIPTION`, `PACKAGES=()`, `SERVICES=()`, `REQUIRES=()`, `OPTIONAL`.
`OPTIONAL=1` marks a feature the control center can switch off; it never
excludes the module from installation — every module the host supports
installs.

## Linking into `$HOME`

The module directory is a GNU Stow package: its plain files link into `$HOME`
as relative symlinks via one `stow --no-folding` run (`-d modules -t $HOME
<name>`). Executables land in `~/.local/bin/dill-do-ts`, configs in `~/.config`.

Kept off stow (generated content and links outside the repo):

- `module.conf`, uwsm `*.common` env fragments, and `plugin/` never link.
- `.in` files are rendered templates.
- `@FIREFOX_PROFILE_DIR@` / `@OBSIDIAN_VAULT@` path segments resolve on the
  host.
- `SYMLINKS=()` entries (`link:target`, absolute `target`) link files the repo
  does not own.

## Layout-bound relative paths

Scripts resolving the repo root or a sibling module through fixed `../` chains
encode layout depth in their path math, so a grep for a layout string misses
them: `dill-do-ts-control-center` and `dill-do-ts-monitor-layout.sh` (5 levels up
from `modules/<name>/.local/bin/dill-do-ts`), `idle-dim.sh` (4 levels to
`modules/`), `waybar-update.sh` (5 levels up through the stow symlink; its
test asserts the resolved root). After a layout change, re-check each
resolved root with its test: `tests/control-center.sh`, `tests/idle.sh`,
`tests/waybar-update.sh`.

## New module or package

1. `modules/<name>/module.conf` + config files.
2. Menu entry in `lib/menu.sh` / `dill-do-ts-control-center` if needed.
3. Packages in `packages/catalog.tsv` (TSV, keep the column order).
4. `tests/<name>.sh`.

## Monitor and workspace ranges

See `docs/agents/monitors-workspaces.md`.

## Vendoring third-party code

When copying third-party code into a module, use the `vendor-third-party-code`
skill.
