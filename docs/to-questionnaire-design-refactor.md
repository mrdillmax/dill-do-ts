# Design consultation: dill-do-ts repo visual refactor

**Purpose:** settle the visual direction and concrete design tokens for a repo-wide
UI refactor of a personal Arch Linux + Hyprland dill-do-ts repo, so the main agent can
write a DESIGN.md and per-component tickets.

**From:** the repo maintainer (via their coding agent), **To:** a strong external
design-capable AI model, **How your answers will be used:** they become the DESIGN.md
design system and the acceptance criteria for per-component refactor tickets.

## Context

This is a personal dill-do-ts repo (Arch Linux + Hyprland, waybar, rofi, dunst, kitty,
fish, matugen) installed into `$HOME` via Stow symlinks. The user wants a refactor of
everything visually — described as "design refactoring" — into a style that is their
own: refined, stylish, minimalist, beautiful, convenient. All UI surfaces are in
scope: waybar (GTK CSS), rofi (rasi themes), dunst, kitty, hyprlock, swayosd OSD,
the rofi-based control center, and the installer's terminal UI (gum with ANSI colors
from `lib/common.sh`). Colors are NOT hand-picked: matugen generates the palette
(`colors.css` / `colors.rasi`) from the user's wallpaper, so the design must be a
structure laid over a dynamic palette. Repo rules: comments and docs in English;
visual changes are verified by the user live after `./install.sh` (sandbox cannot
render the compositor stack fully).

Decisions already locked with the user (do not re-litigate):

- Direction: "matugen-native" — colors come from matugen tokens
  (`@primary`, `@surface-container`, `@on-surface`, ...); the design system adds
  structure: spacing, radii, weights, motion tokens. Colors stay dynamic.
- DESIGN.md lives at the repo root, as an agent-facing artifact like AGENTS.md.
- Implementation order: DESIGN.md first, then waybar, then rofi + control center,
  then the installer TUI, then the rest (dunst, kitty, hyprlock, OSD).
- Scope includes structure and, where needed, layout logic — not only color tweaks.
- Installer gets ANSI color, better formatting, and icon/symbol treatment where the
  terminal supports it.
- Everything changes except the matugen color source itself; waybar keeps
  `@import "colors.css"`.
- Accepted defaults to confirm or improve: transitions shortened to 150–200ms;
  font-weight 400–500 body with 600 max for emphasis (current waybar uses 700–800,
  which the user agreed is wrong); spacing/radius tokens added while colors stay
  matugen's.

Current state facts you should know:

- waybar `style.css`: every widget is a rounded pill (`border-radius: 10px`),
  `font-weight: 700/800` everywhere, bar background `rgba(12,12,12,0.35)` with a
  0.5s background transition, grouped pill clusters for related widgets, active
  workspace filled with `@primary`.
- rofi `launcher.rasi`: already relatively clean — `window` 620px centered, radius
  14px, 2px border in `@outline`, Inter 13, transparent rows, only the selected row
  filled (`@primary-container`), inputbar on `@surface-container-high` with a
  bottom hairline. This is probably the closest to the target style; other rofi
  themes (powermenu) may lag.
- Installer: `gum` backend with `--border normal --border-foreground 6`, ANSI color
  constants in `lib/common.sh` (reset/dim/bold/red/green/yellow/blue), degrades to
  whiptail → dialog → plain bash.
- Fonts: Inter for text, JetBrainsMono Nerd Font for icons (Pango cannot load
  woff2-only icon fonts — a real constraint).

## How to answer

Async, one pass. Answer every question; "I don't know" or "keep the locked decision"
are valid answers. Concrete values (px, weights, ms) are wanted over adjectives.

## Identity and depth

### What is the one-sentence product character of this desktop?

The user's words: refined, stylish, minimalist, beautiful, convenient, "their own".
Translate that into 2–3 concrete character words and one "world" metaphor (per the
unslop method), e.g. "instrument panel at night" vs "gallery".

>

### Should depth come from shadows, surface steps, hairlines, or blur/transparency?

This was the open question (Q13). The waybar bar is already semi-transparent over
the wallpaper; rofi windows use real transparency. Pick ONE depth mechanism for the
whole system and say where the others are forbidden.

>

### What is the single "signature detail" this desktop should repeat everywhere?

One recurring detail only this setup would have (e.g. an accent hairline on focused
elements, a specific corner treatment, icon treatment). Name it and say where it
appears.

>

## Tokens

### Spacing scale: which values, and what is the base unit?

Current values are ad hoc (4, 5, 6, 10, 12, 14, 18). Give the scale for a desktop
bar, rofi rows, menus, and the terminal TUI.

>

### Radius scale: how many radii, and which value for which element class?

Current: bar pills 10px, rofi window 14px, rows 10px, scrollbar 8px. Nested radii
must add up (inner = outer − padding).

>

### Type scale: sizes and weights for bar, rofi, OSD, TUI?

Locked: 400–500 body, 600 max emphasis, Inter + JetBrainsMono Nerd Font for icons.
Give the actual size ladder (bar ~13–14px assumed, rofi 13px currently).

>

### Motion: one easing curve and which durations?

Locked: 150–200ms range. Give exact durations for hover, selection, and bar state
changes, plus what must NOT animate.

>

### Border and separator treatment: hairline weight and opacity rule?

Current: rofi inputbar bottom border 1px `@outline-variant`; tooltip 2px
`@primary_fixed_dim` at 28% alpha. State the rule (which token, what alpha) that
replaces one-offs.

>

## Per-component direction

### Waybar: which of its current traits survive the refactor?

Candidates to keep or kill: pill-per-cluster grouping, filled active workspace,
semi-transparent bar background, icon-only widgets, taskbar window icons inside
workspace chips. For each: keep / change / kill, with the reason.

>

### Rofi: does the launcher's current look become the system template?

If yes, what changes (window width, row padding, selection fill, inputbar) and what
stays. If no, describe the delta.

>

### OSD (swayosd) and dunst: what is the minimal shared language?

Both are transient overlays. One paragraph: how they should relate to rofi/waybar
tokens (radius, surface, accent) without new exceptions.

>

### Installer TUI: what does "stylish" mean inside gum's constraints?

gum supports border styles, foreground colors, padding. Given the ANSI constants
already in `lib/common.sh` and the whiptail/dialog fallbacks, what is the styling
rule set (borders, emphasis, section headers, status colors) that stays legible in
all four backends?

>

## DESIGN.md structure

### What sections must DESIGN.md contain, in order?

Audience: the coding agent doing the refactor and future agents adding modules.
Propose the table of contents and, for each section, one line on what belongs there.

>

### How should DESIGN.md encode values so components can't drift?

Token names, a forbidden-values list, or example snippets? The repo convention is
plain files with inline comments; the file ships in a git clone, so no machine-local
paths.

>

## Anything else?

Anything we didn't ask that a designer would insist on for this specific system?

>
