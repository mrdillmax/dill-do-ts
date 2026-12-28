# fastfetch reference (config.jsonc, modules, colors)

Verified 2026-12-17 against the installed stack:

- **fastfetch 2.72.0-1** — system info display (`pacman -Q
  fastfetch`); ships `fastfetch(1)`.
- matugen template `modules/matugen/.config/matugen/templates/fastfetch.jsonc`
  is the single source and renders `~/.config/fastfetch/config.jsonc`.

Sources, by trust order when they disagree:

- **man**: `fastfetch(1)` — host man page (config locations, JSONC,
  `--gen-config`, `$schema`), read 2026-12-17.
- **host**: `fastfetch --list-modules`, `fastfetch -c` on a rendered
  config, 2026-12-17 — all 16 module names in the repo config resolve.
- **repo**: `modules/matugen/.config/matugen/{config.toml.in,templates/fastfetch.jsonc}`,
  `tests/theme-templates.sh` (validates the template renders to valid
  JSON).

Stamp format: `[version | date | source]`, see `INDEX.md`.

Scope note: the repo ships one small config (arch logo, 16 modules, two
accent colors). This file covers the config shape, the module list, and
the install-vs-matugen render relationship. Full module option syntax
stays in `fastfetch(1)` and the JSON schema.

## Config file and format

- Config search/CLI: `fastfetch -c FILE` reads a specific config; the
  default config lives at `~/.config/fastfetch/config.jsonc`. JSONC =
  JSON with comments. `[man fastfetch(1) | 2.72.0-1 | 2026-12-17]`
- The repo config declares `"$schema":
  "https://github.com/fastfetch-cli/fastfetch/raw/master/doc/json_schema.json"`
  for editor completion; `--gen-config` generates a starter config.
  `[man fastfetch(1) + repo templates/fastfetch.jsonc | 2.72.0-1 | 2026-12-17]`

## Repo config shape

From `modules/matugen/.config/matugen/templates/fastfetch.jsonc`:
`[repo templates/fastfetch.jsonc | 2026-12-17]`

- `logo`: `type: "small"`, `source: "arch"`, `padding: {top: 1, left:
  2}`, `color: {"1": "#8ed5cc", "2": "#9aa5a1"}` — two-number color map
  (logo color indices).
- `display`: `separator: "  "`, `color.keys: "#8ed5cc"`, `color.title:
  "#dde4e1"`.
- `modules` (16, in order): `title, separator, os, kernel, uptime,
  packages, shell, wm, terminal, cpu, gpu, memory, disk, localip,
  break, colors`. All names verified against `fastfetch --list-modules`
  on 2.72.0-1; the rendered config runs clean under `fastfetch -c`.
  `[host --list-modules + fastfetch -c | 2.72.0-1 | 2026-12-17]`

## Matugen owns the config

- The matugen registry entry `templates.fastfetch` is the only writer
  of `~/.config/fastfetch/config.jsonc`. It renders
  `templates/fastfetch.jsonc`, substituting
  `{{colors.primary.default.hex}}` (logo color 1, keys),
  `{{colors.secondary.default.hex}}` (logo color 2) and
  `{{colors.on_surface.default.hex}}` (title). `[repo matugen
  config.toml.in + templates/fastfetch.jsonc | 2026-12-17]`
- Consequence: hand-edits to `~/.config/fastfetch/config.jsonc` are
  lost on the next matugen run; edit the matugen template instead.
  No post_hook — fastfetch reads the config at each invocation, so no
  reload is needed. `[repo config.toml.in | 2026-12-17]`
- `tests/theme-templates.sh` validates the template renders to valid
  JSON — keep that green when editing the template. `[repo
  tests/theme-templates.sh | 2026-12-17]`

## Command-line flags

- `-c, --config` takes a file path or the built-in preset `all` (all
  modules); `-s, --structure "os:kernel:de:cpu:gpu"` picks modules
  inline; `-l, --logo NAME|none`; `--color NAME` colors keys/title.
  `[tldr fastfetch | 2.72.0-1 | 2026-12-27]`

## Repo usage and callers

- fastfetch is **not** in `modules/apps/module.conf` PACKAGES (it is
  catalog-installed); the matugen module's install step renders its
  config into `$HOME`. `[repo module.conf + packages/catalog.tsv | 2026-12-17]`
- Palette source: matugen `{{colors.*}}` roles — see `matugen.md`.
