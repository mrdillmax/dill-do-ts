# Use primary tools in the control center

Remove fallback chains from `dotfiles-control-center` so each action uses its
configured primary tool and reports missing tools clearly.

- [ ] Add `xdg-utils` to `modules/control-center/module.conf` `PACKAGES` so
  `xdg-open` is an explicit required package, then regenerate
  `docs/modules.md` with `scripts/modules-doc.sh`.
- [ ] Notifications/browser/URL/picker/terminal/editor: `notify` uses
  `dunstify` only; `open_browser` uses `firefox` only; `open_url` uses
  `xdg-open` only (remove its notification-with-URL fallback); `message` uses
  `rofi` only; `run_terminal` uses `kitty` only; `editor_command` uses `micro`
  then `$EDITOR` only. Remove `notify-send`, `printf` message fallback,
  `xdg-open` browser fallback, `x-terminal-emulator`, and nano/vim/vi probing;
  report missing tools on stderr.
- [ ] Lock/waybar/wallpaper: `screen_lock` uses `hyprlock` only (no
  `loginctl`/notify fallback); `waybar_start` uses `uwsm app -- waybar` only
  (no direct `waybar`); `wallpaper_outputs` uses `hyprctl -j | jq` only (no
  sed parser); remove the `wallpaper.path` fallback in
  `wallpaper_current_image` so it reads `theme.conf` only (full cleanup in
  ticket 265).
- [ ] Sound: `sound_mixer_available`/`sound_page` use `pavucontrol` only; remove
  `pavucontrol-qt`, `wpctl status`, `pactl info` and notification fallbacks.
- [ ] Packages/updates: `aur_helper` returns `yay` only (remove `paru`); update
  page uses `yay` with `AUR_GPG_FLAGS` only and reports a missing `yay` clearly
  (remove `paru` and `sudo pacman -Syu` fallback); `package_remove` and
  `fzf_remove_script` use `yay` only (remove `sudo pacman -Rns` fallbacks);
  `fzf_install`/`fzf_remove` require `fzf` and error clearly when missing
  instead of redirecting to package search/remove.
- [ ] Keep `spicetify_bin` (PATH then `~/.spicetify/spicetify`) and the
  `dotfiles-system-info` missing-helper message.
- [ ] Tests: update `tests/control-center.sh`, `tests/control-center-rofi.sh`,
  `tests/hyprtools.sh` and related tests for the new primary-only behavior and
  absent fallback strings; prove changed/new tests with mutation checks in
  notes.
- [ ] `make lint` and `./tests/run.sh control-center control-center-rofi
  hyprtools` green.

Facts:
- Inventory items 1-8 (except keep spicetify), 10-19.
- Task 248 and adjacent config-layout tasks may change rofi/wallpaper paths;
  coordinate if they land first.
- The control-center script is also used by tests with stubbed tools; keep
  error output non-interactive when a stubbed primary tool is missing.
