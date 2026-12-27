# Dunst and OSD overlays on the shared surface language

Notifications and volume/brightness overlays become the rofi window at a
smaller size: opaque surface_container, radius 12, hairline, primary only in
the progress fill; critical urgency swaps the hairline to error plus an icon.

**Rewrite required (2026-12-28):** ADR 0013 supersedes ADR 0012 — the
marker is dead, selection uses the primary fill, the bar islands are
translucent. This ticket references the old DESIGN.md; rewrite it before
starting.

Blocked by: 223 (design token checker).

- [ ] matugen dunstrc template: opaque @surface_container frame colour,
  radius 12 equivalent, 1px outline_variant frame, 12px padding, on_surface
  title (weight 600) / on_surface_variant body; critical urgency frame
  swaps to error and carries an icon; low urgency uses on_surface_variant
  text; no marker (toolkit limit, DESIGN.md section 9). dunstrc is ini
  syntax: the checker enforces only colour literals and weight here, radius
  and spacing are manual review per DESIGN.md section 10.
- [ ] swayosd style.css: one icon, one 4px bar, optional tabular percentage,
  about 280px wide, same screen position for volume and brightness; opaque
  surface_container, radius 12, hairline, primary only in the progress
  fill.
- [ ] Remove the osd style.css and dunst template from the checker exempt
  list; ./tests/run.sh design-tokens green.
- [ ] Existing tests green (./tests/run.sh waybar-osd theme-templates
  optional-modules); make lint green.
- [ ] Screenshot before/after for the user's live check (OSD via a volume
  keypress, dunst via a test notification).

Facts:
- Modules verified 2026-12-27: modules/osd/.config/swayosd/style.css exists;
  dunst renders through the matugen dunstrc template.
- Consultation verdict: both are "rofi's window at a smaller size", no new
  exceptions.
