# Transparent bar with islands; selection by primary fill

Supersedes 0012 (opaque surfaces with step depth; the marker is the only
focus cue), decided by the design lead 2026-12-28 and revised the same day
after the first live screenshot: the bar becomes a transparent window
carrying detached **opaque** islands: `@surface_container`, radius 12, 4px
padding, 16px apart. One spacing rhythm everywhere: island padding 4, every
element padding `0 8` (12px island edge to content, 16px between elements).
The 2px primary marker is dead: focus and selection are shown by a solid
`primary` fill with `on_primary` text (active workspace chip, time chip,
selected rows). The bar font is Iosevka Aile (package `ttc-iosevka-aile`);
system UI stays Inter.

Reason: the lead wants the wallpaper visible around the widgets and one
loud, unambiguous selection cue; opaque islands keep the matugen contrast
pairs stable, and the fill removes any ambiguity about what is active.

## Considered Options

- Opaque surfaces with the marker (ADR 0012): superseded — the lead chose
  the transparent bar and the fill over the opaque tray and the marker line.
- Islands at full opacity with the marker kept: rejected — the fill alone
  must read as the selection cue at arm's length.
- Islands at 0.9 alpha (first revision): rejected in the live screenshot —
  the translucency read as washed out; the islands are opaque now.

## Consequences

- `window#waybar` is transparent; every surface (islands included) is
  opaque. Everything else (rofi, dunst, kitty, Hyprland decorations) stays
  opaque too; no shadows, blur or gradients anywhere, as in 0012.
- `scripts/check-design.sh` bans `box-shadow` outright (the inset marker was
  its only legal value); ticket 231 updates the checker and tests, and the
  `box-shadow: none` reset stays legal.
- Tickets 224-229 referenced the marker direction; 224's look is replaced by
  ticket 231, and 225-229 are marked for rewrite before they start.
- GLOSSARY drops the Marker term; the system font (Inter) is untouched —
  Iosevka Aile is a waybar-only font.
