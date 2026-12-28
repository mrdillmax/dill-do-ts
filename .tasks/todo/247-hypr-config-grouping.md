# Group and consolidate Hyprland Lua configs

Bring all Hyprland config sources (`modules/hypr/.config/hypr/*.lua` and the
optional-module fragments under `~/.config/hypr/`: emoji, greeter, lid,
nightlight, osd, recorder, hyprsnow) into the style from 246: related
sections grouped inside each file, sub-configs in one folder, and fragments
placed where they belong with no awkward scatter.

- [ ] Inventory the Hyprland Lua files and their load order; group sections
      inside each file per the 246 convention without changing values.
- [ ] Decide folder layout for sub-configs and optional-module fragments
      against the loader in `hyprland.lua` and the `~/.config/hypr/` flat
      namespace; move files only if every loader, test, and host override
      path is updated.
- [ ] Consolidate files that are split only because of history, checking
      load-order contracts (hypr-float before window rules, input override
      after input defaults, workspace needs monitors).
- [ ] Update tests and scripts that name the moved files (`tests/configs.sh`,
      `tests/style.sh`, binds-cheatsheet, control-center config links).
- [ ] `make lint` and `./tests/run.sh` green; live reload check.

Notes: blocked by 246. Spec 245. Prior work: 100, 151-154 (unverified).
       Loader uses `load_section(name, ctx)` returning `function(ctx)`; keep
       that unless 246 decides otherwise. No behaviour change.
