# Transparent bar with islands; selection by primary fill

Supersedes 0012 (opaque surfaces with step depth; the marker is the only
focus cue), decided by the design lead 2026-12-28. The bar becomes a
transparent window carrying detached islands: `alpha(@surface_container,
0.9)`, radius 12, 4px padding, 8px between islands. The 2px primary marker
is dead: focus and selection are shown by a solid `primary` fill with
`on_primary` text (active workspace, clock, selected rows). The bar font is
Iosevka Aile (package `ttc-iosevka-aile`); system UI stays Inter.

Reason: the lead wants the wallpaper visible around the widgets and one
loud, unambiguous selection cue; a 0.9-alpha island keeps matugen contrast
pairs readable while the fill removes any ambiguity about what is active.

## Considered Options

- Opaque surfaces with the marker (ADR 0012): superseded — the lead chose
  the transparent bar and the fill over the opaque tray and the marker line.
- Islands at full opacity with the marker kept: rejected — the fill alone
  must read as the selection cue at arm's length.
- Lower island alpha (more wallpaper): rejected — below 0.9 the `on_*`
  contrast pairs degrade over saturated wallpapers and cannot be verified.

## Consequences

- `window#waybar` is transparent; islands are the only translucent surface.
  Everything else (rofi, dunst, kitty, Hyprland decorations) stays opaque;
  no shadows, blur or gradients anywhere, as in 0012.
- `scripts/check-design.sh` bans `box-shadow` outright (the inset marker was
  its only legal value); ticket 231 updates the checker and tests, and the
  `box-shadow: none` reset stays legal.
- Tickets 224-229 referenced the marker direction; 224's look is replaced by
  ticket 231, and 225-229 are marked for rewrite before they start.
- GLOSSARY drops the Marker term; the system font (Inter) is untouched —
  Iosevka Aile is a waybar-only font.
