# Hyprland decorations to the design system

Windows frame the desktop instead of fighting it: gaps match the bar margin,
rounding matches the surface radius, no shadow, no blur, and the active window
carries a full 2px primary border while inactive windows stay borderless.

**Rewrite required (2026-12-28):** ADR 0013 supersedes ADR 0012 — the
marker is dead, selection uses the primary fill, the bar islands are
translucent. This ticket references the old DESIGN.md; rewrite it before
starting.

Blocked by: 223 (design token checker).

- [ ] look-and-feel.lua: gaps_in 4, gaps_out 8, rounding 12, shadow off,
  blur off (DESIGN.md sections 4, 8 Hyprland; ADR 0012 forbids both).
- [ ] Active window border 2px primary (full border, not one edge — window
  focus is weaker than a row marker); `border_size` is global in Hyprland,
  so inactive windows stay bordered in outline_variant colour rather than
  borderless.
- [ ] Layer animations at the DESIGN.md section 6 durations, converted to
  deciseconds (2 = 200ms open, 1.5 = 150ms close).
- [ ] Existing hypr tests green (./tests/run.sh hypr-load-order
  hypr-version gestures split-monitor); make lint green.
- [ ] The user's live check covers window focus frames and animation feel;
  note the gamescope capture gap for layer-shell in the report.

Facts:
- Consultation addition (relayed 2026-12-27): "Add Hyprland to the scope.
  Gaps, rounding, borders, shadow, blur and animations shape the look more
  than any one app."
- Current decoration values not yet inspected — the ticket reads
  modules/hypr/.config/hypr/look-and-feel.lua first.
