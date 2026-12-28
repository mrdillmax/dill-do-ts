# Firefox reference (user.js prefs, chrome CSS, profile discovery)

Verified 2026-12-17 against the installed stack:

- **firefox 162.0.1-2** (`pacman -Q firefox`) — INVENTORY baseline was
  162.0-1; re-verified 2026-12-17.
- Repo chrome `modules/apps/.config/mozilla/firefox/@FIREFOX_PROFILE_DIR@/`
  → the Firefox profile dir under `~/.config/mozilla/firefox/`.
- matugen template `modules/matugen/.config/matugen/templates/firefox-colors.css`
  → `<profile>/chrome/colors.css`.

Sources, by trust order when they disagree:

- **upstream**: mozilla-central `modules/libpref/init/all.js` —
  `pref("toolkit.legacyUserProfileCustomizations.stylesheets", false)`
  with the comment "Support for legacy customizations that rely on
  checking the user profile directory for these stylesheets:
  userContent.css, userChrome.css", read 2026-12-17.
- **repo**: `lib/firefox.sh` (profile discovery), `modules/apps/.config/mozilla/firefox/`
  (user.js, chrome/userContent.css.in, chrome/websites/*.css.in),
  `modules/matugen/.config/matugen/{config.toml.in,templates/firefox-colors.css}`,
  `lib/install.sh` (drops the firefox template block when no profile),
  `tests/firefox.sh`.

Stamp format: `[version | date | source]`, see `INDEX.md`.

Scope note: the repo touches exactly one pref and the chrome CSS layer.
Profile prefs, policies and about:config details stay in Mozilla docs.

## The one pref: legacy userChrome/userContent stylesheets

- `user.js` sets
  `user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true)`.
  Upstream default is **false**; without it Firefox ignores
  `chrome/userContent.css` and `chrome/userChrome.css` entirely.
  `[upstream all.js + repo user.js | 162.0.1-2 | 2026-12-17]`
- `user.js` is applied on every startup (it overrides user pref
  changes); the repo file is one pref plus comments. `[repo user.js |
  2026-12-17]`

## Profile discovery (lib/firefox.sh)

- `lib/firefox.sh` finds the profile dir by scanning roots
  `~/.config/mozilla/firefox`, `~/.mozilla/firefox`, and the flatpak
  path, matching `*.default-release` / `*.default` directories; the
  winner fills `@FIREFOX_PROFILE_DIR@` during install. `[repo
  lib/firefox.sh | 2026-12-17]`
- The matugen registry entry `templates.firefox` output path is
  `@HOME@/.config/mozilla/firefox/@FIREFOX_PROFILE_DIR@/chrome/colors.css`
  — the rendered path depends on the discovered profile. When no
  profile is found, `lib/install.sh` **drops the `[templates.firefox]`
  block** from the matugen config instead of rendering a broken path.
  `[repo matugen config.toml.in + lib/install.sh | 2026-12-17]`

## chrome CSS layer

- `chrome/userContent.css` is the entry point; it imports all stylesheets
  with absolute `@HOME@/.config/mozilla/firefox/@FIREFOX_PROFILE_DIR@/chrome/`
  URLs from `userContent.css.in` (with all `@import`s first, matching
  upstream's warning that relative imports can fail):
  `[repo userContent.css.in | 2026-12-28]`
  - `colors.css` — matugen-generated `--md-*` palette variables and
    `--md-scheme`;
  - `websites/_base.css.in` (rendered to `websites/_base.css`) — exact-host
    baseline (`color-scheme`, `accent-color`, scrollbar and selection colors);
  - `websites/*.css.in` (rendered to `websites/*.css`) — per-site restyling.
    Website files must not contain `@import`; the rendered `userContent.css`
    is the single import entry point.
- `userContent.css` is rendered to a **real file** in the profile rather than
  symlinked there. Firefox does not load relative `@import`s from a symlinked
  `userContent.css` whose target lies outside the profile (verified headless
  with Firefox 162.0.1-2 on 2026-12-28: direct rules in the symlink applied,
  but imports resolved nowhere and yielded the default page colors). The
  `websites/*.css.in` files are rendered the same way: with a PSD profile
  symlinked into fuse-overlayfs, Firefox's file-import resolver loops over
  profile-local website symlinks and never opens their targets (strace
  verified 2026-12-28; the default GitHub palette stayed). Rendered profiles
  therefore contain no symlinks under `chrome/`.
- `templates/firefox-colors.css` emits `--md-scheme: dark|light` and,
  for **every** palette color, three custom properties inside `:root`:
  `--md-<name>: <hex>`, `--md-<name>_rgb: <r> <g> <b>`, and
  `--md-<name>_rgb_comma: <r>, <g>, <b>` (matugen loops over `colors`;
  the channel forms use `.red .green .blue` filters for space-separated
  CSS Color 4 syntax and legacy comma `rgb()`/`rgba()` call sites such as
  Google's `--gm3-sys-color-*-rgb` tokens). The `--md-` prefix keeps the palette
  from colliding with site variables; `{{mode}}` is lowercase in
  matugen 4.2.0. `[repo templates/firefox-colors.css + matugen.md |
  2026-12-28]`
- The website files use `@-moz-document domain(...)` blocks mapping
  site variables to `var(--md-*)` palette vars, with `!important` on
  every user-origin override. `[repo chrome/websites/*.css.in |
  2026-12-28]`
- No post_hook on the firefox template — Firefox picks up CSS changes
  on next page load/restart. `[repo matugen config.toml.in | 2026-12-17]`
- The `.in` tail makes `install_module_files` render the file with
  `render_template`/`copy_file`, while the `@FIREFOX_PROFILE_DIR@` segment
  resolves to the discovered profile directory. `[repo lib/install.sh |
  2026-12-28]`

## Command-line flags

- `firefox [URL]`; `--new-window`; `--private-window`; `--search TERM`
  (default engine); `--safe-mode` (extensions off); `--profile DIR URL`
  (separate instances per profile dir — the repo renders
  `@FIREFOX_PROFILE_DIR@`); `--setDefaultBrowser`; headless capture:
  `--headless --screenshot OUT.png URL`. `[tldr firefox | 162.0.1-2 |
  2026-12-27]`

## Repo usage and callers

- `modules/apps/module.conf` PACKAGES includes firefox; the module
  links `modules/apps/.config/` into `$HOME`. `[repo module.conf |
  2026-12-17]`
- `tests/firefox.sh` covers the chrome/profile wiring. `[repo
  tests/firefox.sh | 2026-12-17]`
- Palette source: matugen `{{colors.*}}` roles — see `matugen.md`.
