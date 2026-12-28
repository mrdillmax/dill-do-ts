# Spec: Remove dead fallbacks and make Arch/yay assumptions explicit

Spec for the fallback cleanup across installer helpers, desktop scripts and
the control center. Move it with the last ticket of the chain. The goal is to
keep one supported tool per job on this Arch + Hyprland + yay system and
remove only fallback code that is unreachable on the supported installed
stack. Observable behavior must stay as it was: where a fallback is reachable
in a real scenario, it stays.

**Status:** ready-for-agent

## Problem Statement

The repo carries fallback chains for tools and package managers it does not
use: `paru`, `apt`/`dnf`, `shasum`, `swaylock`, `pavucontrol-qt`,
`x-terminal-emulator`, alternate terminals, `notify-send`, `wpctl`/`pactl`
audio fallbacks, alternate pickers (`gum`/`whiptail`/`dialog`/plain `read` in
per-script UIs), old Hyprland socket locations, and optional markers for a
required OSD.

Some of these are dead on the supported host because the primary package is
installed by bootstrap/module dependencies; others are reachable and must not
change behavior. Each removal must be justified by unreachability on the
supported stack, not merely by the fallback looking defensive. Where a branch
is reachable (for example a stale `hyprsnow` binary can be on PATH, or doctor
runs without a TTY), keep it. Tools installed by default modules such as
`hyprshutdown` and `xdg-open` have no fallback; `xdg-utils` becomes an explicit
required package.

The legacy `~/.config/hypr/wallpaper.path` mirror is dead after the completed
migration to `theme.conf`; remove it and its fallback reads/writes. The TUI
gum/whiptail/dialog/plain fallback ladder is only needed before `gum` exists,
so it lives in `bootstrap.sh`; `lib/tui.sh` is used only after bootstrap and
assumes `gum`.

## Solution

Make the supported assumptions explicit:

- Arch Linux with `pacman` and `yay` only. Remove `apt`/`dnf` and `paru`
  branches; `yay` is the only AUR helper bootstrap recognizes/builds.
- `bootstrap.sh` owns installing `yay-bin`, is fully self-contained for its
  initial confirmation, and does not depend on `lib/tui.sh`. Its local
  confirmation owns the gum → whiptail/dialog → plain-read ladder for the
  pre-gum TTY install.
- After bootstrap `gum` exists, so `lib/tui.sh` uses `gum` only and fails
  clearly if it is missing. Keep `scripts/doctor.sh` unchanged where its plain
  fallback is reachable (non-TTY or no gum).
- Desktop scripts use their primary tool only: `dunstify`, `rofi`, `kitty`,
  `hyprlock`, `hyprshutdown` through the uwsm/systemd scope, `swayosd-client`,
  `pactl` for the mic, `setsid`, `pkill`, `sha256sum`, `xdg-open`, and
  `hyprctl -j | jq`. Add `xdg-utils` as a required package so `xdg-open` is
  always installed.
- OSD is a required module, not an optional one. Remove its `OPTIONAL=1`
  marker and the `playerctl`/`wpctl`/`pactl` fallback commands in waybar.
- `~/.local/state/dotfiles/theme.conf` is the sole wallpaper state. Remove the
  `~/.config/hypr/wallpaper.path` mirror, migration fallback and sync.
- Replace the `wait-iface.sh` Pi-hole pre-start script with systemd ordering
  after `network-online.target` and `unbound.service`.
- Keep the fallbacks that are real behavior: hardware brightness backends,
  Firefox template omission, checksum file discovery, `XDG_*` environment
  defaults, and data defaults. `split-monitor-workspaces` defaults disappear
  with task 264 (plugin removal), not this chain.

## User Stories

1. As an Arch maintainer, I want no `apt`, `dnf` or `paru` branches, so that
   tests and error messages describe the only supported system.
2. As an Arch user, I want a clear message when `yay` or another required tool
   is missing, so that I know to run `./bootstrap.sh` or install it instead of
   silently getting a degraded result.
3. As a fresh-machine user on a TTY, I want `./bootstrap.sh` to confirm package
   steps and build `yay-bin` without depending on `lib/tui.sh` or preinstalled
   `gum`, so that first install works before any dotfiles tooling exists.
4. As a user or script running doctor without `gum` or without a TTY, I want
   its existing plain output and `doctor.sh --json` mode to keep working, so
   that cleanup does not break scripted checks.
5. As a control-center user, I want notifications, browser, terminal, picker,
   editor, mixer, wallpaper and package actions to use the single configured
   tool, so that a missing tool reports an error instead of behaving
   differently.
6. As a Waybar user, I want update and OSD clicks to invoke `yay` and
   `swayosd-client` directly, so that a missing OSD server does not silently
   change the action to `playerctl` or `wpctl`.
7. As a user toggling OSD, I want the module treated as required rather than
   marked optional in generated docs.
8. As a screen-recording user, I want audio failures to fail loudly before or
   during recording instead of silently producing a video without the
   requested audio.
9. As an idle user, I want idle configuration only through the control center
   and `hypridle.service`, so that a second terminal prompt or direct daemon
   process cannot disagree with the service.
10. As a Pi-hole user, I want `pihole-FTL` ordered after the network and
    unbound by systemd, so that there is no custom wait script to maintain.
11. As a maintainer, I want tests updated for each removed branch and proven
    by mutation checks, so that deleted fallbacks cannot creep back unnoticed.

## Implementation Decisions

### Package management and bootstrap

- `lib/packages.sh`: `package_manager` supports `pacman` only; no `apt-get`,
  `dnf` or `unknown` package-manager install branches. AUR installs use `yay`
  with the existing GPG keyserver flags only. Missing `yay` is a clear warning
  naming `./bootstrap.sh`, never a silent skip or `paru` branch.
- `lib/kernel.sh` and `lib/cursor.sh`: AUR package installs use `yay` only;
  remove `paru` and keep a clear error when `yay` is absent.
- `bootstrap.sh`: checks only `yay`; builds `yay-bin` when missing and treats
  `yay` as required (remove `--no-aur` and "AUR packages will be skipped"
  degradation). Keep `--dry-run`, `--yes`, `--no-packages`,
  `--skip-network` and the TTY confirmation flow.
- Update `packages/catalog.tsv` and repository docs that claim `yay/paru` or
  multi-package-manager support. Add `xdg-utils` as a required/default package
  (`System`, `pkg`, `default=yes`) and include it in the default module that
  needs `xdg-open` (control center) so `xdg-open` is always present.

### TUI, installer and bootstrap

- `lib/tui.sh`: remove the gum → whiptail → dialog → plain-bash backend ladder
  and its `tui_has_whiptail`/`tui_has_dialog`/`tui_dialog_tool` helpers; use
  `gum` only (clear error if `gum` is unavailable) because bootstrap installs
  `gum` before the installer or any script uses this library.
- `bootstrap.sh`: do not source `lib/tui.sh` conditionally. Define its local
  `tui_confirm` unconditionally with the gum/whiptail/dialog/plain-read ladder
  before `gum` exists (plus `ASSUME_YES` bypass and non-TTY decline), so
  bootstrap is autonomous and TTY installs behave as before.
- `scripts/doctor.sh`: keep its existing gum/non-TTY plain rendering fallback
  and `--json` behavior; that path is reachable from scripts and non-TTY runs,
  so item 69 stays unchanged.
- `lib/install.sh`: `selected_terminal` returns `kitty` only (no foot,
  ghostty, alacritty or wezterm fallback). `restart_waybar` launches through
  `uwsm app -- waybar` only. `ensure_i2c_group` always adds the user through
  the installer's privilege path instead of branching into a warning-only
  fallback.

### Control center

In `modules/control-center/.local/bin/dotfiles-control-center`:

- `notify`: `dunstify` only. Remove `notify-send` and `printf` fallbacks.
- `open_browser`: `firefox` only. `open_url`: `xdg-open` only, no
  notification fallback when it is missing; add `xdg-utils` to required
  packages.
- `message`: `rofi` only; `run_terminal`: `kitty` only.
- `editor_command`: `micro` then `$EDITOR` only; remove nano/vim/vi probing.
- `screen_lock`: `hyprlock` only; remove `loginctl`/notify fallback.
- `waybar_start`: `uwsm app -- waybar` only; remove direct `waybar`.
- `wallpaper_outputs`: `hyprctl -j | jq` only; remove the `sed` parser.
- `wallpaper_current_image`: read `theme.conf` only; remove the
  `wallpaper.path` migration fallback.
- Sound mixer: `pavucontrol` only; remove `pavucontrol-qt`, `wpctl status`,
  `pactl info` and notification fallbacks.
- AUR/update/remove/search: `aur_helper` uses `yay` only; update page uses
  `yay` with GPG flags only; no `paru` or `sudo pacman -Syu` fallback;
  package removal no longer falls back to `sudo pacman -Rns`; `fzf` install and
  remove require `fzf` rather than redirecting to package search/remove.
- Keep `spicetify_bin` (PATH then `~/.spicetify/spicetify`) and the
  `dotfiles-system-info` missing message.

### Waybar and OSD

- `waybar-update.sh`: `dotfiles-update-check.sh` is found next to the script
  (or via `DOTFILES_UPDATE_CHECK`), never through PATH scanning. `--click`
  uses `yay` with GPG flags only (no `paru`, no `sudo pacman -Syu`). `--refresh`
  fails clearly when `yay` is missing instead of silently reporting `aur=0`.
- `config.jsonc`: `custom/units` uses `dunstify` only; mpris, output/input
  pulseaudio clicks and scrolls use `swayosd-client` only; `custom/mic` uses
  `pactl` only.
- `modules/osd/module.conf`: remove `OPTIONAL=1`; regenerate/update
  `docs/modules.md` and tests so OSD is required.

### Desktop scripts

- `powermenu.sh`: remove both fallback branches: the direct non-uwsm
  `hyprshutdown` branch and the `systemctl poweroff/reboot` branch when
  `hyprshutdown` is missing. `hyprshutdown` is installed by the `hyprtools`
  module (`PACKAGES=(hyprshutdown)`, module installed by default) and uwsm is
  the supported session; keep the single uwsm/systemd-scope `hyprshutdown`
  path.
- `lock-screen.sh`: `hyprlock` only; remove `swaylock`, `loginctl` and
  `notify-send` fallbacks; report a missing `hyprlock` on stderr and fail.
- `brightness-adjust.sh` and `idle-dim.sh`: resolve `panel-brightness.sh` only
  as a sibling in the same installed directory; remove PATH and cross-module
  neighbor searches and report a missing sibling. Keep both hardware backends
  in `panel-brightness.sh`.
- `snow.sh`: keep `hyprsnow_bin`'s `~/.local/bin/hyprsnow` → PATH fallback
  (stale AUR binary behavior is reachable and tested); remove only the
  `setsid` → `nohup` and `pkill` → PID `kill` fallbacks.
- `record.sh`: keep `xdg-user-dir VIDEOS` → `$HOME/Videos`; remove degraded
  audio fallbacks (missing `pactl` → `-a`, failed null-sink/loopback → system
  audio only, and the `start` retry of `both` as `system`) per the accepted
  item 37 decision.
- `idle-tune.sh`: keep the `configure` command and its primary `gum` prompt;
  remove the unreachable whiptail/dialog/plain-read fallback ladder in
  `ask_value` (gum is installed by bootstrap). Manage `hypridle.service` via
  systemd only: remove the direct unit-less `pkill`/`setsid`/`exec hypridle`
  fallback from `reload_hypridle`, `disable_unit`, `set_enabled` and
  `run_manual_guard`; nobody uses a direct daemon outside the service. Keep
  rendering/validation/marker/watch semantics.
- `monitor-layout`: `dunstify` only; remove `notify-send` and stdout fallbacks.
- `monitor-profiles.sh`: use `$XDG_RUNTIME_DIR/hypr/...` only; remove
  `/run/user/...` and `/tmp/hypr` socket fallbacks.

### Rofi, pickers and notifications

- `autostart.sh`: `dunstify` for notifications; `kitty` for terminal prompts;
  `rofi` for all pickers (remove gum, whiptail, dialog, plain-read and
  fzf→choose_line fallbacks); `setsid` only for detached launch.
- `theme-menu.sh`: `rofi` only for menu/path prompts; remove gum, whiptail,
  dialog and plain-read alternatives. Remove `wallpaper_from_hypr`'s
  `wallpaper.path`/`colors.lua` fallback and `sync_wallpaper_path`; read and
  write only `theme.conf` (ticket 265).
- `dunst-history.sh`: `rofi -e` only; remove the `printf` fallback.
- `monitor-profiles.sh` notification behavior is unchanged unless a ticket
  explicitly changes it.
- `modules/hypr/.config/hypr/autostart.lua`: call `autostart.sh run` directly;
  remove the `command -v autostart.sh` guard.

### Systemd / Pi-hole

- Delete `system/wait-iface/wait-iface.sh` and the
  `pihole-FTL.service.d/wait-iface.conf` drop-in.
- Update `pihole-FTL.service.d/wait-net.conf` so `pihole-FTL.service` is
  ordered after `network-online.target` and `unbound.service` (keep the
  network-online ordering, remove the wait-iface comment).
- Remove `wait-iface/*` and the `/usr/local/bin/wait-iface.sh` mapping from
  `lib/system.sh`.

### Wallpaper state cleanup

- `~/.local/state/dotfiles/theme.conf` is the sole source of the current
  wallpaper. Remove the legacy `~/.config/hypr/wallpaper.path` mirror and all
  migration reads/writes (`lib/wallpaper.sh`, `lib/theme.sh`,
  `modules/theme-menu/.local/bin/theme-menu.sh`,
  `modules/control-center/.local/bin/dotfiles-control-center`,
  `scripts/doctor.sh`, `lib/owned.sh`).
- Preserve first-run behavior: `install_default_wallpaper` seeds the default
  wallpaper into `theme.conf` when no valid choice exists (without clobbering
  existing keys or choices), and `theme_wallpaper_path`/doctor/control-center
  read `theme.conf` only. `colors.lua` is no longer a wallpaper source.
- Update docs (`docs/architecture.md`, `docs/agents/tool-docs/matugen.md`,
  `INDEX.md`) to describe `theme.conf` as the state file.

### Script installers

- `scripts/install-hyprsnow.sh` and `scripts/install-spicetify.sh`: use
  `sha256sum` only; remove `shasum -a 256` and error clearly if `sha256sum` is
  unavailable. Keep the Spicetify checksum-file discovery and pinned fallback.

### Kept behavior (no removal)

- `panel-brightness.sh` hardware backends (`brightnessctl` and DDC/CI).
- `snow.sh` `hyprsnow_bin` local-build → PATH lookup.
- `scripts/doctor.sh` plain rendering when no gum or not a TTY.
- `dotfiles-system-info` missing-helper message; no fastfetch/hyprsysteminfo
  fallback exists today.
- `lib/dns.sh` `dig` → `drill`; `lib/monitors.sh` live-session vs `/sys` DRM
  detection and GPU detection; `lib/modules.sh` hyprsnow/spicetify path checks
  (verified separate and correct); Firefox template omission;
  `resolve_iface`/`resolve_autologin_user` prompts; override grep fallback;
  Spicetify checksum-file list; Lua neutral palette/monitor/workspace
  defaults; `XDG_*` env defaults; `linux-lts` safety kernel; ordinary data
  defaults.
- Waybar `custom/dunst` paused-state default and `waybar-mic.sh` empty state
  when `pactl` is unavailable; control-center `waybar` show/hide service
  behavior and other primary tools not listed above.

## Testing Decisions

- Update the existing surface tests for each changed script:
  `tests/packages.sh`, `tests/bootstrap.sh`, `tests/catalog.sh`,
  `tests/control-center.sh`, `tests/control-center-rofi.sh`,
  `tests/hyprtools.sh`, `tests/waybar-update.sh`, `tests/waybar-osd.sh`,
  `tests/waybar-monitor.sh`, `tests/optional-modules.sh`, `tests/idle.sh`,
  `tests/hyprsnow.sh`, `tests/record.sh`, `tests/monitor-profiles.sh`,
  `tests/autostart.sh`, `tests/hypr-load-order.sh`, `tests/install-hyprsnow.sh`,
  `tests/install-spicetify.sh`, `tests/wallpaper.sh`, `tests/snapshot.sh`,
  `tests/theme.sh`, and doctor/system tests that cover the changed paths.
- Cover TUI library gum-only behavior in packages/menu/install tests and keep
  bootstrap's whiptail/dialog/plain confirmation covered with stubs.
- Cover `xdg-utils` in `tests/catalog.sh`/package tests and absence of the
  `xdg-open` notification fallback in control-center tests.
- Prefer behavioral tests with isolated stubs and temp trees; where a removed
  fallback cannot be exercised without a missing binary, assert the primary
  tool is called and the fallback token/branch is absent.
- New or changed tests must be proven by a mutation check (red on the target
  break, green after restore) and recorded in the ticket `notes:`.
- Run `make lint` and `./tests/run.sh <pattern>` for every ticket; run
  `make check` before the final commit if multi-area.

## Out of Scope

- Removing `OPTIONAL=1` from modules other than `osd`; their feature toggles
  and docs remain.
- Config layout refactors in tasks 245-251, the settings/installer wizard in
  226/234/241, and the secondary clipboard work in 252.
- Adding new package managers, GUI dependencies or cross-distro support.
- Removing kept behavior listed above, including `scripts/doctor.sh`'s plain
  rendering and `snow.sh`'s `hyprsnow_bin` PATH lookup.
- Removing the `split-monitor-workspaces` plugin; task 264 owns that and its
  monitor defaults.
- Replacing `monitor-profiles.sh` notifications (only its socket path changes
  here).

## Dependencies and Coordination

- Task 226 (`lib/tui.sh` styling) and tasks 234/241 (settings/installer
  wizard) previously assumed the TUI fallback backends remain in `lib/tui.sh`.
  That decision is superseded: the fallback ladder moves into `bootstrap.sh`
  and `lib/tui.sh` assumes `gum` (installed by bootstrap). Those tasks must not
  reintroduce whiptail/dialog/plain into `lib/tui.sh` and should call the
  autonomous bootstrap/TUI entry without a `paru` or `lib/tui.sh` conditional.
- Task 264 removes `split-monitor-workspaces`; do not keep or restore its
  plugin defaults here.
- Task 244 (`remove hyprmod from installer maintenance`) and task 256 touch
  `lib/install.sh`; coordinate merges/commits so neither overwrites the other.
- Tasks 248 (`waybar/rofi config split`) and 250 (`app/system configs layout`)
  may move files this chain edits. Rebase/path-port the edits if those tasks
  land first; keep the same behavioral acceptance.
- Task 252 has unrelated dirty files in `install.sh`, `lib/install.sh`,
  `modules/hyprsnow/.local/bin/snow.sh` and `lib/owned.sh`; do not stage or
  overwrite unrelated edits when implementing this chain.

## Ticket Breakdown

1. 254 — Arch-only package manager and yay-only helpers/bootstrap.
2. 255 — Move TUI fallback ladder into bootstrap; `lib/tui.sh` gum-only.
3. 256 — Installer primary terminal, uwsm waybar restart and i2c group path.
4. 257 — Control-center primary tools, required `xdg-utils`, no fallback chains.
5. 258 — Waybar update/link hardening and OSD required/primary commands.
6. 259 — Power menu, lock screen and brightness sibling paths.
7. 260 — Snow, recorder and idle service cleanup.
8. 261 — Rofi/autostart/theme/history/monitor scripts and autostart hook.
9. 262 — Pi-hole systemd ordering replaces wait-iface.
10. 263 — Script installers require sha256sum.
11. 265 — Remove legacy `wallpaper.path` state and migration code.
