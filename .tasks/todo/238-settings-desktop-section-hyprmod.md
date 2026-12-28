# Settings: Desktop section and HyprMod boundary

Daily desktop behaviour gathers in one Desktop section; Hyprland options,
keybinds and cursor stay HyprMod's job and are only launched from here.

**Status:** ready-for-agent

Blocked by: 235 (needs the settings shell and action registry).

- [ ] Desktop lists Idle, Lock, Notifications, Autostart, Waybar show/hide,
  Workspaces, Game mode, Float mode, Focus follows mouse, Mouse/touchpad,
  Winter snow (settings page), Keybinds and Hyprland → HyprMod launcher.
- [ ] HyprMod row appears only when `hyprmod` is installed and launches it
  detached via the guarded launcher; no Hyprland options, bind editing or
  cursor override controls are duplicated in Settings (keybinds page stays
  read-only diagnostics).
- [ ] Rows show current state (notifications paused, idle/float/gamemode
  state, snow enabled/disabled, etc.); remove the old Menu quick-toggle
  duplicates and Configuration leftovers so each setting has one home.
- [ ] Winter snow page keeps its detailed settings and shows module state;
  the master on/off switch lives only in Modules (ticket 239).
- [ ] Tests cover Desktop rows, HyprMod presence/launch/absence, state labels
  and duplicate absence anchored after the pipe; mutation check in notes;
  make lint and matching tests green.

Facts:
- Spec: `.tasks/todo/234-unified-settings-and-installer-spec.md`.
- Existing pages/helpers: `menu_page`, `configuration_page`, `idle_page`,
  `workspaces_page`, `focus_mouse_page`, `snow_page`, `keybinds_page`,
  `hyprmod_launch`, `autostart.sh pick`, `gamemode.sh`, `hypr-float.sh`.
- ADR 0010 defines the HyprMod user-overlay boundary.

---
date: 2026-12-28
notes: Scope update 2026-12-28: task 243 removes control-center keybinds_page and its Keybinds entries entirely, so drop the Desktop Keybinds row expecting that page; HyprMod remains the launcher for binds.
