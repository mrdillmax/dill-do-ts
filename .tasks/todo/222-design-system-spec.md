# Spec: repo-wide design system refactor

Feature spec for tickets 223-229 (design system refactor); move it with the
last ticket. Design source: `to-questionnaire-design-refactor.md` answers
from the external design model (relayed 2026-12-27), encoded in `DESIGN.md`
and ADR 0012.

## Problem Statement

The user's desktop looks assembled, not designed: the waybar shouts with
700-800 font weights and pill-on-pill clusters over a hardcoded translucent
black, rofi themes each carry their own literals, and the installer menu is
plain. The user wants everything visible to read as one refined, minimalist,
"of one piece" system in their own style — while colours keep coming from
matugen and the wallpaper.

## Solution

One design system (`DESIGN.md` at the repo root, ADR 0012 for the why) laid
over the matugen palette: opaque surface steps for depth, one signature
marker (2px `primary` on one edge) for every focus cue, a 4px spacing scale,
two radii, a 400-600 type ladder, and one motion curve. Each visible surface
is then restyled to that system, one component per ticket, with a checker
script (`scripts/check-design.sh`) that fails on any forbidden value so the
system cannot drift back.

## User Stories

1. As the desktop owner, I want one visual language across bar, menus,
   overlays, terminal and lock screen, so that the desktop reads as a single
   product rather than a pile of configs.
2. As the desktop owner, I want focus and selection marked by one repeated
   detail (the 2px primary marker), so that I always know where I am at a
   glance.
3. As the desktop owner, I want surfaces to stay opaque, so that matugen's
   contrast pairs hold on every wallpaper I use.
4. As the desktop owner, I want the palette to keep following my wallpaper,
   so that a restyle never freezes colours.
5. As the desktop owner, I want the bar quiet (weight 500, no pills on
   pills), so that content, not chrome, carries my attention.
6. As the desktop owner, I want the bar width steady while the clock ticks,
   so that widgets do not jump mid-task.
7. As the desktop owner, I want rofi selection readable by keyboard alone,
   so that I never hunt for the highlighted row.
8. As the desktop owner, I want all rofi menus to share one theme file, so
   that a future tweak lands everywhere at once.
9. As the desktop owner, I want the installer menu styled inside gum's
   limits, so that setup feels like part of the same desktop.
10. As the desktop owner, I want the installer legible without colour (and
    under `NO_COLOR`), so that status never depends on ANSI alone.
11. As the desktop owner, I want notifications and OSD to speak the same
    surface language as rofi, so that transient overlays feel native.
12. As the desktop owner, I want warnings and errors paired with symbol plus
    word, so that I never decode meaning from colour alone.
13. As the desktop owner, I want Hyprland gaps, rounding and borders to match
    the bar and menus, so that window focus frames the desktop instead of
    fighting it.
14. As a future agent adding a module, I want DESIGN.md sections 9-11 to tell
    me what each toolkit cannot do and which file to import, so that I do not
    reinvent the system.
15. As a future agent, I want `scripts/check-design.sh` to fail on hex
    literals, weight 700+, layout animations and off-scale values, so that
    drift is caught by the test suite, not by review.
16. As the desktop owner, I want before/after screenshots per component on
    the same wallpaper, so that I can verify the refactor visually after
    `./install.sh`.

## Implementation Decisions

- Depth: opaque surface steps + 1px hairlines; no shadows, blur, gradients,
  translucency (ADR 0012). Kitty opacity 1.0.
- Marker: 2px `primary`, one edge, square corners on that edge; per-surface
  placement fixed in DESIGN.md section 8; dunst exempt (toolkit limit).
- Spacing scale 4/8/12/16/24; radii 8 (item) and 12 (surface); nest sum
  12 - 4 = 8.
- Type: px in waybar CSS, pt in rofi/dunst/kitty; weights 400/500/600 max;
  tabular figures for ticking numbers.
- Motion: one curve, 150/180/200ms; colour properties only; no loops; Hyprland
  animations in deciseconds.
- Tokens: waybar GTK CSS has no custom properties — literals carry token-name
  comments; rofi gets one shared theme file imported by all menus.
- Checker: `scripts/check-design.sh` with a per-file exempt list; each
  component ticket removes its files as it lands; wired into the test suite.
- Ticket order (user-approved): 223 checker+tokens first, then waybar, rofi+
  control center, installer TUI, then dunst+OSD, kitty+hyprlock, Hyprland.

## Testing Decisions

- Tests assert external behaviour only: the checker's verdicts on fixture
  files (violation in, FAIL line out; clean file, green), never its grep
  internals.
- `tests/design-tokens.sh` follows tests/AGENTS.md: temp fixtures, mutation
  check recorded in notes, `bash -n` on mutated copies.
- Prior art: `tests/style.sh` (repo-wide text rules over a file list) and
  `tests/third-party.sh` (directory-scoped scans).
- Visual acceptance is the user's live check after `./install.sh` (sandbox
  cannot render the layer-shell stack); each ticket's `check:` names the
  component and the wallpaper pair.

## Out of Scope

- Changing the matugen palette source, its templates' colour values, or the
  wallpaper pipeline.
- Cursor themes (assets/) and browser-internal styling beyond matugen's
  firefox template.
- Keybindings, module structure, installer logic — style only, no behaviour
  change to what the menus do.
- Vendored third-party styles (spicetify Sleek, firefox userContent) beyond
  their exempt status in the checker.

## Further Notes

- Consultation answers live in `to-questionnaire-design-refactor.md` and
  `design-consultation-answers.md` at the repo root; DESIGN.md section 8 is
  the binding encoding, the files are provenance.
- Token names verified on 2026-12-27: waybar template emits every matugen
  role (`@define-color {{name}}`), rofi template lists
  `surface-container-lowest/low/high/highest` explicitly — no template change
  needed for roles.
- GTK3 CSS constraint (no custom properties) came from the external model and
  matches the existing waybar style.css usage of `@define-color` only.

---
date: 2026-12-27
notes: External design consultation relayed and encoded: direction "drafting
  table", opaque surfaces, marker signature. User approved order 223 -> waybar
  -> rofi+cc -> installer -> rest, tickets one per component, before/after
  screenshots wanted.
  GTK window chrome (modules/theming/.config/gtk-3.0/gtk.css) has no refactor ticket and stays checker-exempt with a 'no ticket yet' comment (task 223 facts); a future chrome ticket would claim it.
