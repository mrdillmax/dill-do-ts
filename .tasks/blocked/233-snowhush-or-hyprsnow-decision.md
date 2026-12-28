# Winter snow overlay: reconsider Snowhush vs staying on hyprsnow

Decide later whether to keep `hyprsnow` 1.0.4 or replace it with
Snowhush (`snowhush-bin`), which offers seasonal modes beyond snow.

## Context

- `modules/hyprsnow/` currently ships `snow.sh` (seasonal gate, settings in
  `$STATE_DIR/hyprsnow.conf`, generated `hyprsnow.lua` and legacy
  `hyprsnow.conf`), the Hyprland login hook, and the control-center pages
  under Configuration -> Winter snow.
- The stale AUR `hyprsnow` 0.1.6 was replaced by
  `scripts/install-hyprsnow.sh`, which installs pinned crates.io 1.0.4 into
  `~/.local/bin` via cargo; `lib/modules.sh` and `lib/packages.sh` route it
  as a script package.
- Snowhush (https://github.com/mbezruchko/Snowhush) is at AUR
  `snowhush-bin` 0.17.0; it supports snow, autumn leaves, rain, cherry
  blossom, tray settings, settling on windows and around the cursor, and
  KDE/Hyprland/Sway/niri. It is PolyForm-Noncommercial, heavier, and its
  native settings live in `~/.config/snowhush/settings` (read at startup).

## Subtasks

- [ ] Check the latest upstream `hyprsnow` release and Snowhush release/AUR
      package; compare multi-monitor, window pile-up, top spawn, autumn/other
      seasonal modes, tray/menu controls and license/maintenance status.
- [ ] If the stock or upstream `hyprsnow` still lacks features the user
      wants and Snowhush is maintained, migrate the module to `snowhush-bin`:
      - switch `modules/hyprsnow/module.conf` and
        `packages/catalog.tsv` to `snowhush-bin` (AUR, opt-in);
      - rewrite `snow.sh` to read/write `~/.config/snowhush/settings`
        key=value format, restart Snowhush on changes, and keep the
        December-February gate and `toggle`/`months` commands;
      - adapt the control-center Winter snow pages to Snowhush settings
        (and decide whether the tray UI or fallback-only config editing wins);
      - update `docs/modules.md`, `tests/hyprsnow.sh` (rename if needed),
        `tests/style.sh`, `tests/install-hyprsnow.sh` and remove the cargo
        installer plus script-package handling if unused;
      - verify live on multiple monitors, window pile-up and translucency.
- [ ] If staying on `hyprsnow`, record why in this task's notes and close it
      after the user confirms.

## Notes

- User decision (2026-12-28): keep testing `hyprsnow` 1.0.4 for now; revisit
  later. Snowhush has many more modes/features, but `hyprsnow` may gain
  equivalent features in an update.

---
date: 2026-12-28
notes: Waits for the user's decision after testing hyprsnow 1.0.4; Snowhush (AUR snowhush-bin 0.17.0) adds autumn/rain/cherry-blossom modes, tray settings and cursor/window settling, while an upstream hyprsnow update could close the gap. Check upstream status when revisiting.
