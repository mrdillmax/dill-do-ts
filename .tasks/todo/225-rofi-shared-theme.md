# Rofi shared theme and control center restyle

All rofi menus speak one theme: an opaque surface_container window with a
hairline, raised inputbar, and the left-edge marker replacing the
primary_container selection fill; launcher, powermenu and control center
import the shared file and carry no literals of their own.

**Rewrite required (2026-12-28):** ADR 0013 supersedes ADR 0012 — the
marker is dead, selection uses the primary fill, the bar islands are
translucent. This ticket references the old DESIGN.md; rewrite it before
starting.

Blocked by: 223 (design token checker).

- [ ] New shared theme file under modules/rofi/.config/rofi/ imported by
  config.rasi chain: window opaque @surface-container, radius 12, 1px
  @outline-variant border, 4px padding; keep 620px centred, Inter.
- [ ] Inputbar: @surface-container-high, padding 12x16, bottom hairline
  (replaces the current 1px @outline-variant if already so — verify).
- [ ] Selected row: @surface-container-highest + @on-surface + left marker
  (`border: 0 0 0 2px; border-color: @primary; border-radius: 0 8px 8px 0;`),
  replacing the @primary-container fill; rows padding 8x12, gap 4. The
  per-side shorthand was verified against the installed rofi on 2026-12-27
  (`rofi -dump-theme` echoes `0px 0px 0px 2px`); re-verify in the shared
  theme before shipping.
- [ ] Scrollbar 4px @outline-variant.
- [ ] powermenu.rasi and control-center.rasi reduced to width/columns/lines
  overrides only — no colour or radius literals left in them.
- [ ] Remove the rofi rasi files from the checker exempt list;
  ./tests/run.sh design-tokens green.
- [ ] Existing rofi tests green (./tests/run.sh control-center-rofi
  control-center); make lint green.
- [ ] Screenshot before/after for the user's live check.

Facts:
- launcher.rasi verified 2026-12-27: window 620px radius 14 border 2px
  @outline, inputbar @surface-container-high with bottom hairline, selected
  row @primary-container fill, element radius 10, scrollbar 4px @outline.
- Consultation verdict: the launcher geometry becomes the template; the
  selection fill is the main change.
