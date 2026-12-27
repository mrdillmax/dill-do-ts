# Waybar rework: transparent bar with islands

Replaces the look of task 224 (opaque tray + marker) with the ADR 0013
direction: a transparent bar carrying detached islands, primary fill for
active state, Iosevka Aile font. Hyprland and monitors.lua stay untouched.

Blocked by: 223 (done); design authority: DESIGN.md section 8 + ADR 0013.

## Look

- [ ] `window#waybar` transparent; margin 8 top and sides; height 32.
- [ ] Islands: `alpha(@surface_container, 0.9)`, radius 12, padding 4, 8
      between. Inner items: height 24, radius 8, padding `0 8px` (workspace
      chips `0 6px`). Drop stray `min-height`/`min-width`; a single-icon
      island is never narrower than 32px.
- [ ] Active workspace and clock: `@primary` fill + `@on_primary` text,
      weight 600, no border. Empty workspace chips: `@on_surface_variant`
      text, padding `0 4px`; the active chip stays filled even when empty.
- [ ] Font: Iosevka Aile 14px (500 body, 600 active); icons resolve through
      the JetBrainsMono Nerd Font fallback. Package `ttc-iosevka-aile` in
      `modules/waybar/module.conf` PACKAGES (family name verified via
      `fc-list`: "Iosevka Aile").

## Layout

- [ ] Left: [workspaces] [battery] [drawer: CPU leader; RAM, temperature,
      power-profiles inside].
- [ ] Right: [privacy] [language] [mpris] [drawer: volume leader; mic,
      brightness inside] [drawer: network leader; bluetooth inside]
      [units, update, dunst] [tray].
- [ ] Window-title module removed. No existing module deleted: everything
      lands by meaning and is listed in the report.
- [ ] A hidden drawer child leaves no island and no gap behind it.

## Alerts

- [ ] Separate instances outside the drawers: mic muted, CPU and RAM at 90%
      or above, temperature at 85°C or above. The drawer temperature keeps
      its 80°C threshold. "Mic busy" stays covered by the privacy module.
- [ ] Verify a module instance with an empty format actually disappears;
      if it does not, report before inventing a script.

## Bug fix (separate commit)

- [ ] `pulseaudio#input` on-click falls back to `@DEFAULT_AUDIO_SINK@` for
      the mute toggle; it must be `@DEFAULT_AUDIO_SOURCE@`.

## Float bar, clock, width

- [ ] float.jsonc shares style.css: verify the float bar is not broken;
      `custom/start` must sit on an island. Screenshot it.
- [ ] Clock keeps seconds; verify the width does not change each second;
      enable tnum if it does.
- [ ] Laptop: `hosts/laptop` scale is 1 (physical 1920x1080) → logical
      width 1920; the 1280 check is skipped per the lead. Verify 1920:
      nothing clips, language reads fully, clock centred — with 12 busy
      workspaces, a large tray and open drawers. If it does not fit, do not
      shrink the font; report the missing pixels and where.

## Tests

- [ ] `tests/waybar-monitor.sh` updated to the new layout without dropping
      checks that still make sense; checker and tests updated for the new
      rules (box-shadow ban, alpha islands); `make lint` and the waybar
      tests green; waybar starts from a terminal without CSS/config errors.

Facts:
- 2026-12-28: `ttc-iosevka-aile` 34.9.2-1 installed (extra); family "Iosevka Aile" per fc-list.
- 2026-12-28: hosts/laptop MON_SCALE=1, single eDP-1 preferred mode → logical 1920px.
- 2026-12-28: machine dill-turbo-pc: no battery, no backlight, no BT adapter, PPD inactive, coretemp present; monitors.lua expects HDMI-A-2 (ws 1-6) + DP-1 (ws 7-12), only HDMI-A-2 connected.
- 2026-12-28: waybar 0.16.0; group drawer keys and states verified in docs/agents/tool-docs/waybar.md (man waybar(5), stamped 2026-12-17).

---
date: 2026-12-28
notes: Replaces the look of task 224 (opaque tray + marker, commit c855ee3) per ADR 0013. Commit gate: only after the lead's 'затверджено'; exception committed now: the 224 move to unverified/ together with stage 1 (DESIGN.md, ADR 0013, GLOSSARY, ticket banners).
