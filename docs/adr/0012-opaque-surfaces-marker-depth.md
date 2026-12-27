# Opaque surfaces with step depth; the marker is the only focus cue

> Superseded by 0013 (2026-12-28): transparent bar with islands; selection
> by primary fill. Kept as the record of the earlier decision.

The design refactor (DESIGN.md) had to pick one depth mechanism for every
visible surface. Decided: opaque matugen surfaces — depth comes from the
`surface_container` steps plus 1px `outline_variant` hairlines; no shadows,
blur, gradients or translucency anywhere, including Hyprland decorations.
Focus and selection are shown by one signature detail: a 2px `primary` marker
on one edge with square corners on that edge. Reason: matugen's `on_*`
contrast pairs assume an opaque surface, and a wallpaper showing through
breaks that assumption; the old waybar `rgba(12,12,12,0.35)` literal also
ignores the palette and fails in a light scheme.

## Considered Options

- Shadows for depth: rejected — the drafting-table character wants ruled
  edges, not float, and shadows would be a second depth mechanism beside the
  surface steps.
- Translucent bar with blur (the previous look): rejected — contrast pairs
  degrade over an arbitrary wallpaper, and the user cannot verify 4.5:1 on a
  moving background.
- Filled `primary` selection (rofi's previous `primary_container` row, the
  bar's filled active workspace): rejected — a solid accent block competes
  with content; the marker is quieter and repeats as one detail everywhere.

## Consequences

- The waybar bar becomes solid `surface`; users who want the wallpaper showing
  through must use a file override, not a repo change.
- Kitty opacity is pinned to 1.0.
- `scripts/check-design.sh` enforces the forbidden list, so a future
  "just add a shadow" change fails the test suite, not review.
- Dunst cannot draw one-sided borders and gets no marker — a recorded
  exception, not an oversight.
