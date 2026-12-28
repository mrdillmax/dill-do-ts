# DESIGN.md — the visual language of this desktop

Every visible surface in this repo follows this file. Colours are not
hand-picked: matugen generates the palette from the user's wallpaper
(`colors.css` for waybar, `colors.rasi` for rofi, rendered templates for the
rest). What this file fixes is the structure laid over that palette: surfaces,
spacing, type, motion, and the one detail that marks focus. When a component
and this file disagree, this file wins; when this file is silent, follow the
nearest component section.

The mechanical rules in section 10 are enforced by `scripts/check-design.sh`
(run by `./tests/run.sh design-tokens`). A component ticket removes its files
from the checker's exempt list as it lands.

## 1. Character

A quiet working desktop where the wallpaper supplies the colour and one
solid fill shows what is active.

- **Words:** quiet, exact, of one piece.
- **World:** a drafting table seen through glass. Detached islands float at
  the edges; the thing in hand wears a filled accent.

Restraint test: if a surface could belong to any product by swapping its name,
it is not following this file yet.

## 2. Rules

Short imperatives. These outrank every component section below.

1. Depth comes from **surface steps**, 1px hairlines, and the bar's detached
   islands. No drop shadows, no blur, no gradients. The bar window itself is
   transparent; its islands are opaque `@surface_container`. Everything
   stays opaque, including Hyprland decorations. Kitty opacity is 1.0.
2. No `box-shadow` anywhere; the only legal line is the `box-shadow: none`
   reset.
3. **Selection and active state:** a solid `primary` fill with `on_primary`
   text (active workspace, clock, selected rows). No marker rule, no outline
   cue. The fill is the one focus signal.
4. Matugen `on_*` contrast pairs assume an opaque surface. Every surface is
   opaque, so the pairs always hold; if a role looks wrong, fix the surface,
   not the text colour.
5. Body text reaches 4.5:1 against its surface; the active `primary` fill
   reaches 3:1 against island and wallpaper. Verify on dark, light and highly
   saturated wallpapers before calling a component done.
6. One icon family: JetBrainsMono Nerd Font (Material Design glyphs), the same
   size within one surface. No emoji as icons.
7. There is no warning colour in the Material roles: `tertiary` plus an icon
   for warning, `error` for critical. Never colour alone — a symbol or word
   always accompanies it.
8. Numbers that tick (clock, percentages) use tabular figures so nothing
   shifts while the value changes.

## 3. Colour roles

Token names differ per stack — waybar GTK CSS uses underscores
(`@surface_container`), rofi uses hyphens (`surface-container`) — same matugen
role. No hex value appears in any hand-written config.

| Role | Token | Used for |
|---|---|---|
| Base surface | `surface` | terminal body |
| Island / floating surface | `surface_container` | bar islands, rofi window, dunst, OSD |
| Hover, input field | `surface_container_high` | hovered rows, rofi inputbar |
| Primary text | `on_surface` | all body text on islands and trays |
| Secondary text | `on_surface_variant` | placeholders, meta, low urgency, empty workspace chips |
| Hairline | `outline_variant` | 1px full-opacity edges (see section 6) |
| Selection, active | `primary` fill + `on_primary` text | active workspace, clock, selected rows, progress fills |
| Warning | `tertiary` + icon | updates available, muted mic |
| Critical | `error` | failed units, critical battery |

## 4. Spacing and radius

Base unit 4px. Spacing scale: **4, 8, 12, 16, 24**. The 1px and 2px values
are strokes (hairline, critical frame), not spacing.

| Context | Values |
|---|---|
| Waybar | 8 margin from the top and screen edges, bar 36 tall, island padding 4, every element padding `0 8` (12px island edge to content, 16px between elements and islands), single-module islands pad `4 12` to the same 12px inset, inner item height 28 / radius 8, tray spacing 16 |
| Rofi | 4 window padding, 8×12 row padding, 4 between rows, 12×16 inputbar |
| Dunst, OSD | 12 padding, 8 between elements |
| Hyprland | `gaps_in = 4`, `gaps_out = 8` (matches the bar margin) |
| Installer TUI (cells) | 0, 1, 2 only: 2 indent, 1 blank line between sections |

Two radii only:

- `radius-item` = **8px**: rows, workspace chips, buttons, inputs, scrollbar.
- `radius-surface` = **12px**: bar islands, rofi window, dunst, OSD, Hyprland
  windows.

A surface pads its items by 4px, so 12 − 4 = 8 and the nest adds up (ignore the
1px hairline in the sum). No 999px pills anywhere. The installer TUI uses
square `normal` borders.

## 5. Typography

Units differ by stack: waybar CSS uses px; rofi, dunst and kitty font strings
use points (at 96 DPI, 1pt ≈ 1.33px — rofi's `Inter 13` is about 17px, not
13px). Weights: 400 body, 500 emphasis, 600 maximum. Never 700+.

| Role | Value | Weight |
|---|---|---|
| Bar text | Iosevka Aile 14px | 500 |
| Bar active workspace, clock | Iosevka Aile 14px | 600 |
| Bar icons | JetBrainsMono Nerd Font | 400 |
| Rofi input | Inter 13pt | 400 |
| Rofi row | Inter 11pt | 500 |
| Rofi secondary text | Inter 10pt | 400 |
| Dunst title / body | Inter 11pt | 600 / 400 |
| OSD label | 13px | 500 |
| Hyprlock clock / date | 72pt / 14pt | 500 / 400 |
| Kitty | 11pt | 400 |
| Installer TUI | terminal size | bold for headers only |

The bar font is Iosevka Aile (`ttc-iosevka-aile`, waybar `PACKAGES` only);
the system UI font stays Inter (`UI_FONT`). Icons never come from the text
font: they resolve through the JetBrainsMono Nerd Font fallback at the same
size within one island.

Clock and percentages use tabular figures: try Pango
`<span font_features='tnum=1'>` in waybar formats and verify it live.

## 6. Borders and motion

Strokes:

- **Hairline:** `1px solid outline_variant`, full opacity. Floating surface
  edges (rofi, dunst, OSD, tooltip) and under the rofi inputbar.
- **Critical:** `1px error` frame.
- No alpha on any border — this replaces the old 28% `primary_fixed_dim`
  tooltip border and the 2px `outline` rofi frame.
- Bar islands are separated by 8px of space, never by separator glyphs or
  lines.

Motion — one curve, `cubic-bezier(0.2, 0, 0, 1)`:

| Change | Duration |
|---|---|
| Hover | 150ms |
| Selection, active workspace, bar state | 180ms |
| Overlay and window open | 200ms |
| Close | 150ms |

Transition `background-color`, `color` and `box-shadow` only, named
individually — never `transition: all`. Never animate width, padding or any
layout property, font weight, clock and value text, or wallpaper recolour. No
blinking and no looping animation, including critical battery: `error` colour
plus an icon, static.

Rofi has no CSS transitions; its motion comes from Hyprland layer animations.
Hyprland speeds are in deciseconds: `2` = 200ms, `1.5` = 150ms.

## 7. States

One row each; every interactive element uses the same vocabulary.

| State | Look |
|---|---|
| Idle | transparent on the island surface, `on_surface` text |
| Hover | `surface_container_high` fill, 150ms |
| Selected | `primary` fill + `on_primary` text |
| Active | `primary` fill + `on_primary` text |
| Disabled | `on_surface_variant` text, no fill change on hover |
| Urgent | `error` text or frame + icon, static, no blink |

## 8. Components

### Waybar

- Bar: **transparent** `window#waybar`; 8px margin from the top and screen
  edges; 36px tall. The wallpaper shows between the islands.
- Islands: opaque `@surface_container`, radius 12, padding 4, 16px apart
  (4 + 8 margin + 4). One spacing rhythm everywhere: every element inside an
  island carries padding `0 8px` — workspace chips included — so the island
  edge sits 12px from the content and neighbours sit 16px apart.
  Single-module islands (language, mic alert, battery, tray) pad `4 12` so
  their content keeps the same 12px inset. Tray icons use the same 16px.
  No stray margins, spacing or
  padding anywhere else. Inner items: 28px tall, radius 8 (4 + 28 + 4 = the
  36px island). A single-icon island is never narrower than 32px.
- Exactly one space between an icon and its value in every format (config
  formats and script output included).
- Active workspace chip and the time chip: `@primary` fill + `@on_primary`
  text, weight 600. No border, no marker. The clock is one neutral island:
  the date chip stays `@on_surface`, only the time chip (24px, radius 8) is
  filled. Window icons inside a workspace chip carry no background of their
  own — the filled chip is the only fill.
- Empty workspace chips: `@on_surface_variant` text; the active chip keeps
  the `@primary` fill even when empty.
- Font: Iosevka Aile 14px, weight 500 (active 600); icons resolve through
  the JetBrainsMono Nerd Font fallback. Iosevka Aile is not monospace, but
  its digits 0-9 measure equal at both weights (verified with Pango), so
  the clock width never shifts.
- Layout: left `[workspaces] [battery] [drawer: CPU leader; RAM, temperature,
  power-profiles inside] [cpu alert] [ram alert] [temp alert]`; right
  `[language] [drawer: media control + volume leader; mic, brightness
  inside] [mic alert] [drawer: network leader; bluetooth inside] [status
  island: units, update, dunst] [tray]`. No window-title module. Existing
  modules are regrouped, never deleted (the privacy module is the one
  exception: its built-in instance leaves an empty island when idle, which
  the island design forbids). A hidden drawer child leaves no
  island and no gap behind it.
- Alerts are separate instances outside the drawers: mic muted (a custom
  module driven by `pactl subscribe` events, no polling — pulseaudio does
  not drop its box on an empty format), CPU/RAM at 90% or above,
  temperature at 85°C or above. The temperature inside the drawer keeps its
  80°C threshold. A built-in module instance with an empty format must
  disappear completely — verify it, do not assume it.
- Clock keeps its seconds; the bar width must not shift while they tick
  (verified: equal digit widths, no tnum needed).
- Accept when: nothing clips at the logical screen width; the language reads
  fully; the clock sits centred; hover, active and urgent read differently.

### Rofi (launcher, powermenu, control center)

> ADR 0013 supersedes the marker direction below; ticket 225 rewrites this
> section before implementation.

The launcher's current geometry becomes the system template, with these
changes:

- Window: opaque `surface_container`, radius 12, 1px `outline_variant` border,
  4px padding; keep 620px width, centred, Inter.
- Inputbar: `surface_container_high`, padding 12×16, bottom hairline.
- Selected row: `surface_container_highest` + `on_surface` + left marker
  (`border: 0 0 0 2px; border-color: @primary; border-radius: 0 8px 8px 0;`)
  — replaces the `primary_container` fill. Verify the per-side border with
  `rofi -dump-theme` before shipping; rasi has no guaranteed per-side
  shorthand, and a silently dropped border loses the marker.
- Rows: padding 8×12, gap 4. Scrollbar: 4px wide, `outline_variant`.
- All three themes `@import` one shared `.rasi` file; each overrides only
  width, columns and line count, and carries no colour or radius literal.
- Accept when: the selection reads clearly by keyboard alone.

### Dunst and OSD (swayosd)

> ADR 0013 supersedes the marker wording below; ticket 227 rewrites this
> section before implementation.

Both are the rofi window at a smaller size: opaque `surface_container`, radius
12, 1px `outline_variant`, 12px padding, `on_surface` text,
`on_surface_variant` secondary text. `primary` appears only in a progress
fill. Dunst critical urgency swaps the hairline to `error` and adds an icon;
low urgency uses `on_surface_variant` text. Dunst cannot draw a one-sided
border, so it gets no marker — do not fake one. The OSD is one icon, one 4px
bar and an optional tabular percentage, about 280px wide, in the same screen
position for volume and brightness. Matugen templates render the colours for
both.

### Hyprland (decorations)

> ADR 0013 supersedes the direction below; ticket 229 rewrites this
> section before implementation.

`gaps_in = 4`, `gaps_out = 8`, rounding 12, no shadow, no blur. The active
window keeps a full 2px `primary` border (a single edge is too weak for window
focus); `border_size` is global in Hyprland, so inactive windows stay bordered
in `outline_variant` colour rather than borderless. Layer animations at the
section 6 durations (deciseconds).

### Hyprlock

> ADR 0013 supersedes the direction below; ticket 228 rewrites this
> section before implementation.

Clock and date per section 5. A 2px `primary` shape line under the input
field — the marker, same rule as everywhere.

### Kitty

> ADR 0013 supersedes the direction below; ticket 228 rewrites this
> section before implementation.

Opacity 1.0. Active tab carries the `▌` marker in the title template. Colours
from the matugen theme only.

### Installer TUI

> ADR 0013 supersedes the direction below; ticket 226 rewrites this
> section before implementation.

Stylish here means aligned, sparse and readable without colour.

- Headers: `▌ Title` — marker in blue, title bold, no box.
- Boxes: one `--border normal` box for the final summary, padding `0 2`.
- Body: default foreground; `dim` only for text the user can skip.
- Status is symbol plus word, so colour is never the only signal:

| State | Unicode | ASCII fallback | ANSI |
|---|---|---|---|
| ok | `✓ ok` | `+ ok` | green |
| warning | `! warn` | `! warn` | yellow |
| error | `✗ error` | `x error` | red |
| running | `· run` | `- run` | blue |

- Marker fallback: `|` when the locale is not UTF-8 or `TERM=linux`.
- Colour off when `NO_COLOR` is set or output is not a TTY.
- ANSI 16 colours only, from `lib/common.sh`; gum borders point at blue (4),
  not cyan (6).
- whiptail and dialog receive plain strings with no ANSI escapes; titles,
  order and wording match the gum path, widget colours stay theirs.
- Copy: sentence case; one name per action from menu to result; errors say
  what failed and what to do.
- Accept when: all four backends show the same steps and words, and a
  `NO_COLOR` run loses no information.

## 9. Toolkit limits

What each stack cannot do, and the approved substitute.

- **GTK3 CSS (waybar):** `@define-color` exists, CSS custom properties do not
  — `var(--spacing-sm)` will not work. Write the literal with its token name
  in a comment and let the checker verify it:
  `padding: 4px 8px;      /* space-1 space-2 */`
  `border-radius: 8px;    /* radius-item */`
- **Rofi:** variables are allowed in the shared `.rasi` file; no CSS
  transitions exist (Hyprland layer animations instead).
- **Dunst:** no one-sided borders — a limitation of the widget, recorded
  here so no component pretends otherwise.
- **Pango:** cannot load woff2-only icon fonts; name only installed families.
- **Hyprland:** animation speeds are deciseconds, not milliseconds.
- **gum/whiptail/dialog:** only ANSI 16; escapes must be stripped for the
  fallback backends.

## 10. Forbidden

Split by who enforces it, so no rule sits only in prose.

Enforced by `scripts/check-design.sh` (fails outside the exempt list):

- hex (`#rrggbb`), `rgb(`, `rgba(`, `hsl(` literals in hand-written configs
- `font-weight` of 700 or more (or `bold` where a number is expected)
- `transition: all`, or any transition duration above 200ms
- spacing values outside 0, 4, 8, 12, 16, 24 (1px/2px are strokes)
- radii outside 0, 8, 12
- `box-shadow` with any value except the `none` reset
- `linear-gradient`

Manual review — the checker does not grep these reliably:

- translucent surfaces anywhere (islands included), and blur (Hyprland lua,
  GTK node properties)
- emoji as icons
- spacing and radius rules in non-CSS templates (`dunstrc`, `hyprlock.conf`,
  `kitty.conf`): the checker's spacing/radius rules key on CSS and rasi
  property syntax, so for these files it enforces only the format-neutral
  rules (colour literals, weight, gradient, shadow); the rest is checked by
  eye against sections 4-6.

## 11. Adding a module

1. Read sections 2–7 before writing any style.
2. Rofi-based menus: `@import` the shared theme file; override only width,
   columns, line count.
3. Waybar: `@import "colors.css"`, then map roles per section 8 with token
   comments per section 9.
4. New rendered surfaces go through matugen templates (section 3 roles only).
5. Run `./tests/run.sh design-tokens` and the module's own test; remove the
   module's files from the checker's exempt list.
6. Screenshot before and after on the same wallpaper when restyling an
   existing component.

## 12. Verification

- `./tests/run.sh design-tokens` — mechanical rules of section 10.
- `./tests/run.sh style` — repo text conventions (unchanged by this file).
- Live, after `./install.sh`: check each changed component on a dark and a
  light wallpaper; the active fill must read at arm's length over the
  wallpaper; the clock must not shift the bar.
- `scripts/ui-shot.sh` for capture where the harness supports the client; the
  layer-shell gap is documented in `docs/agents/tool-docs/gamescope.md`.
