# Split and group waybar and rofi configs

Apply the 246 convention to waybar (`config.jsonc` 393 lines, `style.css`
240) and rofi (`config.rasi`, `launcher.rasi` 183, `powermenu.rasi` 156,
control-center `control-center.rasi` 152): split oversized files into
sub-configs using each tool's include mechanism, and group related options
inside every file.

- [ ] Verify waybar's include mechanism and rofi's `@import` behaviour for
      splitting modules and styles (verify-external-options skill); write the
      parent loader and sub-config files in one folder per convention.
- [ ] Split `waybar/config.jsonc` (modules/bar groups) and `style.css`
      (global, bar, islands, modules) into named sub-configs; keep rendered
      output identical.
- [ ] Split rofi themes per 246 while keeping the shared-theme work of 225
      compatible (coordinate: do not reintroduce literals 225 removes).
- [ ] Group sections inside remaining rasi/JSONC/CSS files per convention.
- [ ] `make lint`, `./tests/run.sh` green (design-tokens, control-center-
      rofi, waybar tests); live check after `./install.sh`.

Notes: blocked by 246. Spec 245. Visual values belong to DESIGN.md,
       222-design-system-spec, 225-rofi-shared-theme, 229; this ticket changes structure
       only. Waybar tree lives in `modules/waybar/.config/waybar/` and rofi
       in `modules/rofi/.config/rofi/` plus
       `modules/control-center/.config/rofi/`.
