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
  (user.js, chrome/userContent.css.in, chrome/websites/*.css),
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

- `chrome/userContent.css` is the entry point; it imports:
  `[repo userContent.css.in | 2026-12-28]`
  - `colors.css` — matugen-generated palette variables;
  - `websites/bitwarden.css`, `websites/github.css`, `websites/youtube.css`
    — per-site restyling.
- `userContent.css` is rendered to a **real file** in the profile rather than
  symlinked there. Firefox does not load relative `@import`s from a symlinked
  `userContent.css` whose target lies outside the profile (verified headless
  with Firefox 162.0.1-2 on 2026-12-28: direct rules in the symlink applied,
  but imports resolved nowhere and yielded the default page colors). The
  `websites/*.css` files stay symlinked: an import from the real
  `userContent.css` into a profile-local symlink does load.
- `templates/firefox-colors.css` emits, for **every** palette color,
  two custom properties inside `:root`:
  `--<name>: <hex>` and `--<name>_rgb: <r> <g> <b>` (matugen loops over
  `colors`; `_rgb` uses `.red .green .blue` filters for
  `rgb()`/`color-mix()`-style use). `[repo templates/firefox-colors.css
  | 2026-12-17]`
- The website files use `@-moz-document domain(...)` blocks mapping
  site variables to `var(--background)`-style palette vars. `[repo
  chrome/websites/*.css | 2026-12-17]`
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
