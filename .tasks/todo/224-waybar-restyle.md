# Waybar restyle to the design system

The bar becomes a quiet drafting-table tray: solid surface background, flat
widgets on surface_container trays, bottom marker on the active workspace,
weight 500 with 600 only on the active chip, 150-180ms colour transitions.

Blocked by: 223 (design token checker).

- [ ] Bar background: solid @surface, kill the rgba(12,12,12,0.35) literal
  and the 0.5s transition; height about 32px.
- [ ] Widget groups become trays: @surface_container, radius 12, 4px padding;
  remove per-widget backgrounds inside trays (DESIGN.md section 8 Waybar).
- [ ] Active workspace: @surface_container_highest + @on_surface + bottom
  marker (`border-radius: 8px 8px 0 0; box-shadow: inset 0 -2px @primary;`).
- [ ] Weights: 500 body, 600 active workspace only; every 700/800 dies.
- [ ] Hover: @surface_container_high at 150ms; urgent keeps @error + icon,
  static.
- [ ] Tabular figures for clock and percentages (Pango tnum, verify live).
- [ ] Taskbar window icons stay: 16px, 4px gap.
- [ ] Remove modules/waybar/.config/waybar/style.css from the checker exempt
  list; ./tests/run.sh design-tokens green.
- [ ] Existing waybar tests green (./tests/run.sh waybar-monitor
  waybar-osd waybar-restart waybar-update).
- [ ] Screenshot before/after on the same wallpaper for the user's live
  check; make lint green.

Facts:
- Current style.css verified 2026-12-27: weight 700/800 throughout, radius
  10px pills, rgba literal bar, 0.5s transitions, alpha(@on_primary, 0.22)
  taskbar highlight.
- DESIGN.md sections 4-8 carry the target values.
