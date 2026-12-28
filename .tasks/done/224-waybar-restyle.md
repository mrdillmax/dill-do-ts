# Waybar restyle to the design system

The bar becomes a quiet drafting-table tray: solid surface background, flat
widgets on surface_container trays, bottom marker on the active workspace,
weight 500 with 600 only on the active chip, 150-180ms colour transitions.

**Look superseded (2026-12-28):** ADR 0013 replaces this direction —
transparent bar with islands and primary fill; ticket 231 does the rework.

Blocked by: 223 (design token checker).

- [x] Bar background: solid @surface, kill the rgba(12,12,12,0.35) literal
  and the 0.5s transition; height about 32px (config.jsonc margin 8/8,
  height 32).
- [x] Widget groups become trays: @surface_container, radius 12, 4px padding;
  per-widget backgrounds inside trays removed (DESIGN.md section 8 Waybar).
- [x] Active workspace: @surface_container_highest + @on_surface + bottom
  marker (`border-radius: 8px 8px 0 0; box-shadow: inset 0 -2px @primary;`).
- [x] Weights: 500 body, 600 active workspace only; every 700/800 dies.
- [x] Hover: @surface_container_high at 150ms; urgent keeps @error, static
  (the §7 "+ icon" half is unreachable: the workspace format carries no
  urgent glyph and CSS cannot inject one — recorded deviation).
- [ ] Tabular figures for clock and percentages (Pango tnum, verify live) —
  deferred to the user's live check: the sandbox cannot render waybar, and
  Inter digits are uniform-width by default.
- [ ] Bar icon typography (14px Nerd Font / 400, DESIGN.md §5) — not
  separable in CSS: icons share the label text node with digits; recorded
  limitation, live check.
- [x] Taskbar window icons stay (flat chips, radius-item); the 16px glyph
  size is waybar-rendered, not CSS-settable — live check item.
- [x] Remove modules/waybar/.config/waybar/style.css from the checker exempt
  list; ./tests/run.sh design-tokens green (26 assertions).
- [x] Existing waybar tests green except the pre-existing waybar-monitor
  mpris-on-click mismatch (fails on HEAD too; split into task 230).
- [ ] Screenshot before/after on the same wallpaper for the user's live
  check; before-shot impossible in sandbox (documented gamescope gap), user
  captures both live around ./install.sh.
- [x] make lint green.

Facts:
- Current style.css verified 2026-12-27: weight 700/800 throughout, radius
  10px pills, rgba literal bar, 0.5s transitions, alpha(@on_primary, 0.22)
  taskbar highlight.
- DESIGN.md sections 4-8 carry the target values.

---
date: 2026-12-28
commit: `c855ee3`
files: `modules/waybar/.config/waybar/style.css modules/waybar/.config/waybar/config.jsonc scripts/check-design.sh tests/design-tokens.sh`
check: After ./install.sh: check the active workspace marker is visible on light and dark wallpapers, the bar does not jump when the clock ticks, hover fills read at 150ms. ./tests/run.sh design-tokens must be green.
done: Superseded by task 231 (ADR 0013 transparent island bar, verified live); the opaque tray and marker look was never kept.
notes: Before-shot impossible in sandbox: ui-shot.sh permission denied + documented waybar/gamescope 3.17 gap (zxdg_output_manager_v1, docs/agents/tool-docs/gamescope.md). User captures the before-shot live before ./install.sh.
  Findings: (1) waybar-monitor mpris on-click assertion fails on clean HEAD (git stash repro: 16 passed 1 failed) — pre-existing, split into task 230. (2) Checker box-shadow rule now allows 'box-shadow: none' (tooltip reset layer), fixture covers both marker and none lines; design-tokens 26/26. (3) Tooltip reset needed because the GTK theme paints background/border/shadow on tooltip nodes.
  Review (both axes) fixes applied: tray radius/padding overrides on standalone modules removed (DESIGN.md 8: trays keep radius 12/4px); active workspace transition 180ms per section 6; muted output/source and dunst paused moved error->tertiary (section 3 Warning role, icon swap verified in config format-muted/format-source-muted and dunst exec glyphs); dead duplicate padding rules removed; urgent comment corrected (section 7 '+ icon' unreachable: workspace format has no urgent glyph, recorded deviation); checker box-shadow exemption tightened to exact 'box-shadow: none'. Judgment calls recorded: privacy keeps @primary (active-status accent); taskbar focused window stays flat (inside the marker-carrying active chip); bar icon 14px/400 not CSS-separable (icons share the label text node) — live check item. CSS parse check: Gtk.CssProvider parse OK (stub palette), only pre-existing -gtk-icon-effect dialect warning. design-tokens 26/26, lint ok, suite 212+1 pre-existing (task 230), gamescope-render green.
