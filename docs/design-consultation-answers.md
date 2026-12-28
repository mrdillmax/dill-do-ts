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

> **Sentence:** A quiet working desktop where the wallpaper supplies the colour and one small marker shows where you are.
> **Words:** quiet, exact, of one piece.
> **World:** a drafting table. Flat trays at the edges, ruled divisions, and one marker on the thing in hand.

### Should depth come from shadows, surface steps, hairlines, or blur/transparency?

This was the open question (Q13). The waybar bar is already semi-transparent over
the wallpaper; rofi windows use real transparency. Pick ONE depth mechanism for the
whole system and say where the others are forbidden.

> **Surface steps**, with 1px hairlines to close the edge of floating surfaces. This closes Q13.
>
> | Level | Token | Use |
> |---|---|---|
> | 0 | `surface` | bar background, terminal |
> | 1 | `surface_container` | bar groups, rofi window, dunst, OSD |
> | 2 | `surface_container_high` | hover, input field |
> | 3 | `surface_container_highest` | selected or active item |
>
> Forbidden: drop shadows, blur, gradients and translucent backgrounds, in Hyprland decorations too. Kitty opacity is 1.0. The one `box-shadow` allowed is the inset marker below. Reason: matugen's `on_*` contrast pairs assume an opaque surface, and a wallpaper showing through breaks that assumption.

### What is the single "signature detail" this desktop should repeat everywhere?

One recurring detail only this setup would have (e.g. an accent hairline on focused
elements, a specific corner treatment, icon treatment). Name it and say where it
appears.

> **The marker:** a 2px `primary` rule on one edge of the thing in focus. The corners on that edge are square, the others stay rounded.
>
> | Surface | Form |
> |---|---|
> | waybar active workspace | bottom edge: `border-radius: 8px 8px 0 0; box-shadow: inset 0 -2px @primary;` |
> | rofi selected row | left edge: `border: 0 0 0 2px; border-radius: 0 8px 8px 0;` |
> | installer section header | `▌` before the title |
> | kitty active tab | `▌` in the title template |
> | hyprlock | a 2px `shape` line under the input field |
> | OSD | the `primary` progress fill |
>
> Dunst cannot draw a one-sided border, so it gets no marker. Do not fake one. Hyprland's active window keeps a full 2px `primary` border because a single edge is too weak for window focus.

## Tokens

### Spacing scale: which values, and what is the base unit?

Current values are ad hoc (4, 5, 6, 10, 12, 14, 18). Give the scale for a desktop
bar, rofi rows, menus, and the terminal TUI.

> Base unit 4px. Scale: **4, 8, 12, 16, 24**. The 1px and 2px values are strokes, not spacing.
>
> | Context | Values |
> |---|---|
> | Bar | 8 margin from screen edges, 4 group padding, 8 item horizontal padding, 8 between groups |
> | Rofi | 4 window padding, 8×12 row padding, 4 between rows, 12×16 input |
> | Dunst, OSD | 12 padding, 8 between elements |
> | Hyprland | `gaps_in = 4`, `gaps_out = 8` (matches the bar margin) |
> | TUI (cells) | 0, 1, 2 only: 2 indent, 1 blank line between sections |

### Radius scale: how many radii, and which value for which element class?

Current: bar pills 10px, rofi window 14px, rows 10px, scrollbar 8px. Nested radii
must add up (inner = outer − padding).

> Two radii.
>
> - `radius-item = 8px`: rows, workspace chips, buttons, inputs, scrollbar.
> - `radius-surface = 12px`: bar groups, rofi window, dunst, OSD, Hyprland windows.
>
> A surface pads its items by 4px, so 12 − 4 = 8. Ignore the 1px hairline in this sum. No 999px pills. The TUI uses square `normal` borders.

### Type scale: sizes and weights for bar, rofi, OSD, TUI?

Locked: 400–500 body, 600 max emphasis, Inter + JetBrainsMono Nerd Font for icons.
Give the actual size ladder (bar ~13–14px assumed, rofi 13px currently).

> Units differ: waybar CSS uses px, while rofi, dunst and kitty font strings use points (at 96 DPI, 1pt ≈ 1.33px). So the current rofi `Inter 13` is about 17px, not 13px.
>
> | Role | Value | Weight |
> |---|---|---|
> | Bar text | 13px | 500 |
> | Bar active workspace | 13px | 600 |
> | Bar icons | 14px Nerd Font | 400 |
> | Rofi input | Inter 13pt | 400 |
> | Rofi row | Inter 11pt | 500 |
> | Rofi secondary | Inter 10pt | 400 |
> | Dunst title / body | Inter 11pt | 600 / 400 |
> | OSD label | 13px | 500 |
> | Hyprlock clock / date | 72pt / 14pt | 500 / 400 |
> | Kitty | 11pt | 400 |
> | TUI | terminal size | bold for headers only |
>
> Use tabular figures for the clock and percentages so the bar does not shift. In waybar formats try Pango `<span font_features='tnum=1'>` and verify it live.

### Motion: one easing curve and which durations?

Locked: 150–200ms range. Give exact durations for hover, selection, and bar state
changes, plus what must NOT animate.

> Curve: `cubic-bezier(0.2, 0, 0, 1)`.
>
> | Change | Duration |
> |---|---|
> | Hover | 150ms |
> | Selection, active workspace, bar state | 180ms |
> | Overlay and window open | 200ms |
> | Close | 150ms |
>
> Transition `background-color`, `color` and `box-shadow` only. Name them; no `transition: all`.
> Never animate: width, padding or other layout, font weight, clock and value text, wallpaper recolour. No blinking or looping, including critical battery (use `error` colour and an icon).
> Rofi has no CSS transitions, so its motion comes from Hyprland layer animations. Hyprland speed is in deciseconds: `2` means 200ms, `1.5` means 150ms.

### Border and separator treatment: hairline weight and opacity rule?

Current: rofi inputbar bottom border 1px `@outline-variant`; tooltip 2px
`@primary_fixed_dim` at 28% alpha. State the rule (which token, what alpha) that
replaces one-offs.

> - Hairline: `1px solid outline_variant`, full opacity. Use it on floating surface edges (rofi, dunst, OSD, tooltip) and under the rofi input.
> - Marker: `2px primary`, focus and selection only.
> - Critical: `1px error` frame.
> - No alpha on any border. This replaces the 28% `primary_fixed_dim` tooltip border and the 2px `outline` rofi frame.
> - Separate bar groups with space. No separator glyphs or lines.

## Per-component direction

### Waybar: which of its current traits survive the refactor?

Candidates to keep or kill: pill-per-cluster grouping, filled active workspace,
semi-transparent bar background, icon-only widgets, taskbar window icons inside
workspace chips. For each: keep / change / kill, with the reason.

> | Trait | Verdict | Reason |
> |---|---|---|
> | Pill per cluster | **Change** | Keep the groups as 12px-radius trays on `surface_container`. Remove backgrounds from widgets inside them. |
> | Filled `primary` workspace | **Change** | `surface_container_highest`, `on_surface`, bottom marker. A solid accent block competes with content. |
> | Semi-transparent bar | **Kill** | Solid `surface`. The `rgba(12,12,12,0.35)` literal ignores matugen and fails in a light scheme. |
> | Icon-only widgets | **Keep, with limits** | Fine for network, Bluetooth, volume, each with a tooltip. Battery shows its percentage. |
> | Taskbar icons in chips | **Keep** | They tell you what is on a workspace. 16px, 4px gap. |
> | 700–800 weights, 0.5s transition | **Kill** | Already agreed. |
>
> Target bar height: about 32px.
>
> Accept when: no colour literals; no weight above 600; hover, active and urgent look different from each other; bar width stays steady as the clock ticks.

### Rofi: does the launcher's current look become the system template?

If yes, what changes (window width, row padding, selection fill, inputbar) and what
stays. If no, describe the delta.

> **Yes**, with these changes.
>
> - Keep: 620px width, centred, Inter, transparent idle rows, raised input with a bottom hairline.
> - Window: opaque `surface_container`, radius 12, 1px `outline_variant`, padding 4.
> - Input: `surface_container_high`, padding 12×16.
> - Selected row: `surface_container_highest`, `on_surface`, left marker. This replaces the `primary_container` fill.
> - Rows: padding 8×12, gap 4.
> - Scrollbar: 4px wide, `outline_variant`.
>
> Put these in one shared `.rasi` file that launcher, powermenu and control center `@import`. Each theme overrides only width, columns and line count.
>
> Accept when: all menus import the shared file and contain no colour or radius literals of their own; the selection reads clearly by keyboard alone.

### OSD (swayosd) and dunst: what is the minimal shared language?

Both are transient overlays. One paragraph: how they should relate to rofi/waybar
tokens (radius, surface, accent) without new exceptions.

> Both are rofi's window at a smaller size: opaque `surface_container`, radius 12, 1px `outline_variant`, 12px padding, `on_surface` text, `on_surface_variant` secondary text. `primary` appears only in progress fill. Dunst critical urgency swaps the hairline to `error` and adds an icon; low urgency uses `on_surface_variant` text. The OSD is one icon, one 4px bar and an optional tabular percentage, about 280px wide, in the same screen position for volume and brightness. Matugen templates render the colours for both.

### Installer TUI: what does "stylish" mean inside gum's constraints?

gum supports border styles, foreground colors, padding. Given the ANSI constants
already in `lib/common.sh` and the whiptail/dialog fallbacks, what is the styling
rule set (borders, emphasis, section headers, status colors) that stays legible in
all four backends?

> Stylish here means aligned, sparse and readable without colour.
>
> - **Headers:** `▌ Title`, marker in blue, title bold. No box.
> - **Boxes:** one `--border normal` box, for the final summary, padding `0 2`.
> - **Body:** default foreground. `dim` only for text the user can skip.
> - **Status:** symbol plus word, so colour is never the only signal.
>
> | State | Unicode | ASCII fallback | ANSI |
> |---|---|---|---|
> | ok | `✓ ok` | `+ ok` | green |
> | warning | `! warn` | `! warn` | yellow |
> | error | `✗ error` | `x error` | red |
> | running | `· run` | `- run` | blue |
>
> - **Marker fallback:** `|` when the locale is not UTF-8 or `TERM=linux`.
> - **Colour off:** when `NO_COLOR` is set or output is not a TTY.
> - **Colours:** ANSI 16 only, from `lib/common.sh`. Point gum borders at blue (4) instead of cyan (6).
> - **whiptail / dialog:** pass plain strings with no ANSI escapes. Match titles, order and wording, and leave their widget colours alone.
> - **Copy:** sentence case, one name per action from menu to result, errors say what failed and what to do.
>
> Accept when: all four backends show the same steps and words, and a `NO_COLOR` run loses no information.

## DESIGN.md structure

### What sections must DESIGN.md contain, in order?

Audience: the coding agent doing the refactor and future agents adding modules.
Propose the table of contents and, for each section, one line on what belongs there.

> 1. **Character:** the sentence, three words and the drafting table.
> 2. **Rules:** surface depth, the marker, contrast, as short imperatives.
> 3. **Colour roles:** which matugen token serves which role. No hex values.
> 4. **Spacing and radius:** scales and the nesting sum.
> 5. **Typography:** the ladder, with px and pt marked.
> 6. **Borders and motion:** allowed strokes, durations, curve.
> 7. **States:** idle, hover, selected, active, disabled, urgent, one row each.
> 8. **Components:** waybar, rofi, dunst, OSD, hyprlock, kitty, Hyprland, installer TUI.
> 9. **Toolkit limits:** what each stack cannot do and the approved substitute.
> 10. **Forbidden:** a greppable list.
> 11. **Adding a module:** which shared files to import and which checks to run.
> 12. **Verification:** commands and the live visual checklist.

### How should DESIGN.md encode values so components can't drift?

Token names, a forbidden-values list, or example snippets? The repo convention is
plain files with inline comments; the file ships in a git clone, so no machine-local
paths.

> Use token names, a forbidden list and a check script. Add snippets only for the marker and states.
>
> GTK3 CSS (waybar) has `@define-color` but **no custom properties**, so `--spacing-sm` or `var()` will not work there. Rofi can define variables in a shared `.rasi` file. For waybar, write the literal with its token name:
>
> ```css
> padding: 4px 8px;      /* space-1 space-2 */
> border-radius: 8px;    /* radius-item */
> ```
>
> Add a small repo script that fails on:
>
> - hex, `rgb(` or `rgba(` literals outside matugen templates and outputs
> - `font-weight` of 700 or more
> - `transition: all`, or a duration above 200ms
> - spacing outside 0, 4, 8, 12, 16, 24
> - radius outside 0, 8, 12
> - `box-shadow` without `inset`
> - `linear-gradient`
>
> Use repo-relative paths only. Each token is defined once in DESIGN.md.

## Anything else?

Anything we didn't ask that a designer would insist on for this specific system?

> - **Check token names first.** Read the generated `colors.css` and `colors.rasi`; they may use `-` or `_`. If a role above is missing, add it to the matugen template. The colour source stays the same.
> - **Add Hyprland to the scope.** Gaps, rounding, borders, shadow, blur and animations shape the look more than any one app.
> - **Test three wallpapers:** dark, light and highly saturated. Body text needs 4.5:1; the marker needs 3:1 against its surface.
> - **One icon family:** Nerd Font, preferably the Material Design set, same size within a surface. No emoji.
> - **No warning colour exists** in the Material roles. Use `tertiary` with an icon, and `error` for critical.
> - **Screenshot before and after** each component on the same wallpaper.
> - **Ticket 0:** shared tokens, matugen template roles and the check script, before the waybar ticket.
