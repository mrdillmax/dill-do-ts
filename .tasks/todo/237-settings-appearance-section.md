# Settings: Appearance section

Wallpaper, theme mode, colour scheme, accent colour and fonts/icons form one
Appearance section with state-aware rows.

**Status:** ready-for-agent

Blocked by: 235 (needs the settings shell and action registry).

- [ ] Appearance lists Wallpaper, Theme mode, Color scheme, Accent color and
  Fonts and icons; each row routes to the existing page/action moved from
  the old Style tab.
- [ ] Rows show the current value where a cheap reader exists (theme
  mode/scheme/accent from state files, font/appearance values) and keep the
  page loop readable after a change.
- [ ] Retire the old Style tab/page once empty; no duplicate entry remains in
  another section.
- [ ] Tests cover section rows, state labels, routing and absence of the old
  Style root; mutation check in notes; make lint and matching tests green.

Facts:
- Spec: `.tasks/todo/234-unified-settings-and-installer-spec.md`.
- Existing pages: `style_page`, `wallpaper_page`, `theme_mode_page`,
  `theme_scheme_page`, `theme_accent_page`, `appearance_page` in
  `modules/control-center/.local/bin/dotfiles-control-center`.
- Theme state lives outside the repo (`$STATE_DIR/theme.conf` and matugen
  output); never write stowed repo files.
