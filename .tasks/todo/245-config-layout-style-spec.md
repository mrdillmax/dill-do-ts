# Spec: unified config layout and style

Feature spec for tickets 246-251. User request (2026-12-28): put every
hand-written config file into one style (aesthetic minimalism), split large
configs into sub-configs, group configs into folders, group related options
inside each file, and consolidate configs that are currently split where
splitting is not warranted.

This is structure and surface style of config files, not the visual design
system: DESIGN.md and tickets 222-229 own rendered look, this spec owns how
the config sources themselves are written, split, and placed.

## Problem Statement

Config sources grew piecemeal: some are one long file, some are split across
several modules or files without a clear rule, and section order, comments,
and whitespace differ from file to file. The repo already has a shipped title
line rule (`tests/style.sh`) and earlier splits (task 100 hypr Lua, task 101
kitty trim), but no single convention says what belongs in a file, when to
split, where a sub-config lives, or how sections inside one file are ordered.

## Scope

In scope: hand-written config files linked from `modules/*/.config/` (and
system configs under `system/` if the inventory finds them in the same
shape). Includes Lua, CSS, JSONC, TOML, INI, conf, fish, rasi, and `.in`
templates as sources.

Out of scope: vendored third-party files (for example spicetify Sleek
`user.css`, firefox website overrides), app-managed files (vesktop
`settings.json`), generated output (matugen-rendered files, `managed.tsv`),
and shell scripts that happen to live under `.local/bin/`. Matugen template
files are in scope only for structure (section order, comment header); their
rendered output must stay byte-identical.

## User Stories

1. As the desktop owner, I can open any config file and recognise the same
   structure: title comment, short overview, grouped sections in a fixed
   order, trailing newline, no clutter.
2. As the desktop owner, no config file is too long to scan; oversized files
   are split into named sub-configs loaded by the parent.
3. As the desktop owner, related configs sit together in one folder instead
   of scattered across unrelated directories or modules.
4. As the desktop owner, options inside a file are grouped by concern (what
   they control) rather than accreted in edit order.
5. As the desktop owner, configs that were split when they should not have
   been are merged back or moved beside their siblings.
6. As a future agent, I know where a new sub-config goes and how to write it
   without guessing a style.

## Implementation Decisions

- One written convention (a new `docs/` page or a section in an existing
  doc, decided by ticket 246) states: title line with em dash, allowed
  comment syntax per format, section header/divider form, section order,
  blank-line spacing, file naming, when to split, sub-config folder layout,
  and where the include/loader line goes.
- Splitting is driven by tool support and size; each split verifies the
  tool's include mechanism (verify-external-options skill) before editing.
- Splitting preserves effective behaviour: every option still loaded once,
  in a valid order, with rendered output unchanged where a template is
  involved.
- Folder grouping keeps the stow layout contract (`modules/<name>` maps to
  `$HOME`; see modules/AGENTS.md). Moves update grep hits in scripts, tests,
  control-center file links, and docs.
- The convention is enforced mechanically where testable (title line,
  section header/divider form, ordering, max line budget) by extending
  `tests/style.sh` or a sibling test; mutation check recorded in `notes:`.

## Ticket Order

- 246 — define the style/folder/split convention and inventory every config.
- 247 — Hyprland Lua configs: group sections, fix scatter across modules.
- 248 — waybar and rofi configs: split oversized files, group sections.
- 249 — matugen templates: group into folders and align structure.
- 250 — app and system configs: split, group, consolidate.
- 251 — final sweep: enforce convention, confirm every inventory row done.

246 blocks 247-251. Move this spec with ticket 251.

## Out of Scope

- Changing any config value or rendered look (DESIGN.md tickets 222-229).
- Refactoring shell scripts under `.local/bin/`; task 101 already recorded the
  control-center script decision (leave as code, not a config).
- Changing the installer or stow safety model.

## Testing Decisions

- Behaviour preservation for splits: a test or before/after render check
  where the tool has a parser; otherwise the parent still loads every
  sub-config and the user's live check covers the app.
- Convention checks live in the shell suite per tests/AGENTS.md with temp
  fixtures where practical; each new assertion gets a mutation check.
- Visual acceptance stays with the user's live check after `./install.sh`.
