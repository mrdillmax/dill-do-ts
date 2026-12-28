---
name: ui-visual-check
description: Change or verify rendered UI such as waybar, rofi, hyprlock, control-center menus, settings, dunst/OSD, kitty, or theme, applying DESIGN.md tokens and capturing a self-check screenshot.
---

Before styling, read `DESIGN.md` sections 2–7 and the component section; when it is silent, follow the nearest existing component. Run `./tests/run.sh design-tokens` (`scripts/check-design.sh`): colour literals, weight 700+, shadows, gradients, `transition: all` or over 200ms, off-scale spacing and radii fail. Remove a file from the checker's exempt list when its component lands; add an exemption only for a tracked ticket.

Run `scripts/ui-shot.sh <config-tree> -- <client>`, read the printed PNG before reporting, and name in the report which client was seen.

The repo's layer-shell stack (rofi, waybar, hyprlock, control-center menus) hits a documented gamescope gap — no frames without an xdg-toplevel window, plus waybar's missing `zxdg_output_manager_v1`. Fall back to property-level checks and name the gap in the report (`docs/agents/tool-docs/gamescope.md`). Live verification on dark and light wallpapers stays with the user.
