# Kitty and hyprlock on the design system

The terminal and the lock screen join the system: kitty opaque at 1.0 with
the marker in the active tab title; hyprlock clock per the type ladder with a
2px primary line under the input field.

**Rewrite required (2026-12-28):** ADR 0013 supersedes ADR 0012 — the
marker is dead, selection uses the primary fill, the bar islands are
translucent. This ticket references the old DESIGN.md; rewrite it before
starting.

Blocked by: 223 (design token checker).

- [ ] kitty matugen template + kitty.conf: opacity pinned 1.0; active tab
  carries the marker glyph in the title template; colours from the matugen
  theme only.
- [ ] hyprlock matugen template: clock 72pt weight 500, date 14pt weight
  400; a 2px primary shape line under the input field (the marker rule).
  First check where the lock screen layout actually lives: the repo also
  carries modules/idle/.config/hypr/hyprlock.conf.in — style whichever file
  renders the final hyprlock.conf, not both blindly.
- [ ] Remove the kitty and hyprlock templates from the checker exempt list;
  ./tests/run.sh design-tokens green.
- [ ] Existing tests green (./tests/run.sh theme-templates qt-theme); make
  lint green.
- [ ] Screenshot before/after for the user's live check.

Facts:
- Templates verified 2026-12-27: modules/matugen/.config/matugen/templates/
  kitty.conf and hyprlock.conf render the colours; hyprlock output is
  ~/.config/hypr/hyprlock.conf.
- DESIGN.md sections 5 and 8 carry the values.
