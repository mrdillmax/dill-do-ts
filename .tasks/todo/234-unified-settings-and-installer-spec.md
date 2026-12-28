# Spec: Unified settings menu and installer wizard

Spec for the unified rofi settings menu and the terminal installer wizard;
move it with the last ticket of the chain. Design interview decisions
(2026-12-28): settings stay a rofi shell until the planned Quickshell
migration replaces the UI layer; the installer is a full-screen TUI wizard,
not a separate GTK app.

**Status:** ready-for-agent

## Problem Statement

Everyday configuration is spread across ten flat rofi tabs (Docs, Menu,
Features, Style, Configuration, Configs, Install, Uninstall, Update, Power)
and several separate menus. The same toggle appears in more than one place
(Winter snow in three), pages bury related rows apart, there is no way to
search outside the current page, and rows often hide their current state in
the label only after opening. A user coming from a phone or a desktop
settings app expects one entry point, clear sections, live state and search.

The installer (`./install.sh`) is a flat maintenance menu, not a guided
first-run flow: there is no step sequence, no progress or summary, and no
clear way to move back between steps. The user wants it to feel like a
serious installer while keeping the existing tested `lib/` engine and no
extra GUI dependency.

## Solution

Turn `dotfiles-control-center` into one **Settings** menu with six sections
(Network, Display & Sound, Appearance, Desktop, Modules, System), a
`Search settings…` entry that finds every leaf action by its section path,
live state in row labels, one canonical home per setting, and a row that
launches HyprMod for Hyprland options, keybinds and cursor. Existing rofi
entry points (Super + Space, waybar Wi-Fi/Bluetooth clicks) keep working.

Turn `./install.sh` into a full-screen TUI **installer wizard**: welcome
summary with detected host/GPU/monitors/CPU, the first-time setup steps
(Profile → Packages → Configuration files → System → Kernel → Finish) with
Back/Next/Cancel, progress and a finish summary, plus the Maintenance
actions in the same terminal UI. The wizard drives the existing `lib/`
stage functions in-process and keeps `--dry-run` headless behaviour.

## User Stories

1. As a desktop owner, I want one Settings entry point with six clear sections, so that I do not have to remember which of ten tabs hides a setting.
2. As a desktop owner, I want each setting to live in exactly one place, so that two copies cannot disagree about state.
3. As a desktop owner, I want to type part of a setting name on the root screen and find it anywhere in Settings, so that I do not hunt through pages.
4. As a desktop owner, I want a row to show its current state (e.g. `Wi-Fi: connected`, `Idle: on`), so that I can read the setup without opening every page.
5. As a desktop owner, I want toggling a module to refresh the row in place, so that the menu does not close and reopen on every flip.
6. As a desktop owner, I want module on/off switches in one Modules section, so that enabling/disabling a feature feels like managing apps.
7. As a desktop owner, I want module-specific pages (Winter snow, Idle, Recording) to keep their detailed settings next to that module's state, so that I can tune what I just enabled.
8. As a desktop owner, I want Hyprland rows to launch HyprMod rather than mirror its options, so that two editors never fight over the same keys.
9. As a desktop owner, I want keybinds, cursor and Hyprland options to stay HyprMod's job, so that I do not learn a second place for them.
10. As a desktop owner, I want Wi-Fi and Bluetooth clicks in waybar to open the matching pages, so that the bar keeps doing what it does today.
11. As a desktop owner, I want Super + Space to open the Settings root, so that my existing muscle memory still works.
12. As a desktop owner, I want Esc to return one level up, so that keyboard-only navigation stays predictable.
13. As a desktop owner, I want Search settings… to list actions with their section path and act on selection, so that search is not a dead-end viewer.
14. As a desktop owner, I want Settings changes to survive `./install.sh` and `git pull`, so that the menu never dirties the repository.
15. As a desktop owner, I want existing module scripts and state files to stay the source of truth, so that a later Quickshell UI can reuse them without reimplementation.
16. As a desktop owner, I want the installer to open with a summary of the detected host, GPU, monitors and CPU level, so that I can confirm the target before touching anything.
17. As a desktop owner, I want the first-time setup as ordered steps with Back and Next, so that I can review a previous choice without restarting.
18. As a desktop owner, I want a step where I choose packages by category and app, so that the installer does not install everything blindly.
19. As a desktop owner, I want to see which step is running and what finished, so that a long install does not look stuck.
20. As a desktop owner, I want a final summary naming what ran and where the backup/log lives, so that I know what to check if something looks off.
21. As a desktop owner, I want the wizard to stay open after a failed step, so that one error does not close the whole session.
22. As a desktop owner, I want maintenance actions (doctor, DNS check, restore, sync, remove modules, uninstall, hooks) reachable from the same installer UI, so that there is no second menu to learn.
23. As a desktop owner, I want a visible dry-run toggle in the wizard, so that I can preview every step before applying it.
24. As a desktop owner, I want `./install.sh --dry-run` to keep working headlessly, so that CI and agents can preview the install.
25. As a desktop owner, I want the fallback backends (whiptail/dialog/plain bash) to still work, so that the wizard is usable over SSH or without gum.
26. As a maintainer, I want Settings leaves described in one registry with state and action handlers, so that sections and search cannot drift from each other.
27. As a maintainer, I want the installer wizard to call existing `lib/` stage functions in-process, so that no flag translation or duplicate install logic appears.
28. As a maintainer, I want tests for section routing, search dispatch, state labels and wizard navigation via stubbed pickers/TUI, so that regressions fail in the suite.

## Implementation Decisions

- Settings UI stays a rofi shell inside `dotfiles-control-center`; no new
  GTK/Python app and no new runtime dependency. Logic stays in existing
  module helpers/state files; the rofi layer is thin so the planned
  Quickshell migration can replace the UI shell later.
- Root sections: **Network** (Wi-Fi, Bluetooth), **Display & Sound**
  (Monitors, Display/DDC brightness, Monitor layout, Night light, Sound,
  Recording), **Appearance** (Wallpaper, Theme mode, Color scheme, Accent
  color, Fonts and icons), **Desktop** (Idle, Lock, Notifications,
  Autostart, Waybar show/hide, Workspaces, Game mode, Float mode, Focus
  follows mouse, Mouse/touchpad, Winter snow, Keybinds, Hyprland → HyprMod),
  **Modules** (all module on/off switches), **System** (Updates, Disks,
  Power/battery, Packages, Configs, System info, Docs, Installer/Uninstall).
- One canonical home per setting. Module enable/disable lives only in
  Modules; section pages keep only the module's detailed settings and show
  its state read-only. Duplicate toggles in old Menu/Configuration/Features
  pages are removed.
- HyprMod boundary (ADR 0010): Settings never duplicates Hyprland options,
  keybinds or cursor selection; the Hyprland row launches HyprMod.
- Every Settings action is described once in a registry (label, icon/state
  reader, handler, section path). Section pages and `Search settings…` are
  rendered from that registry; search is a flat list of leaf actions with a
  `Section › Page › Label` path, and choosing a result runs the action or
  opens the page.
- Navigation: root titled Settings; Esc backs up one level; toggles keep
  their page loop and refresh labels; `dotfiles-control-center --wifi` and
  `--bluetooth` open those pages directly.
- Settings never write repository files: user changes go to state files /
  generated configs outside the repo, consistent with ADR 0010/0011. The
  existing monitor/workspace/dock/cursor writers remain tracked by tasks
  215-221 and are not reimplemented here.
- Scope of this chain: consolidate existing settings and features first;
  no generic raw config editor. New options are added later per module with
  the state-file + generated-config pattern.
- Installer: `./install.sh` keeps a `--dry-run`/`--help` CLI and becomes
  the single interactive entry: a full-screen TUI wizard built on
  `lib/tui.sh` (gum → whiptail → dialog → plain bash), opening with the
  detected host/GPU/monitors/CPU summary. Setup steps call existing `lib/`
  stage functions in-process: Profile → Packages → Configuration files →
  System → Kernel → Finish. Steps support Back/Next/Cancel, show progress
  and end in a summary with backup and log paths. Failures keep the wizard
  open.
- Maintenance lives in the same installer UI: Doctor, DNS check, Restore,
  Sync, Remove modules, Uninstall, Git hooks, and HyprMod when installed.
  A visible dry-run toggle forwards `--dry-run` exactly as the current menu
  does; headless `./install.sh --dry-run` still runs the dry-run stages with
  no TUI.
- No separate installer app or GUI toolkit dependency; bootstrap still
  opens the same `./install.sh` wizard after prerequisites.

## Testing Decisions

- Tests assert external behaviour only: section lists, routing to pages,
  live state labels, search results and dispatch, absence of duplicate
  toggles (pipe-anchored per task 181 gotcha), and wizard step transitions
  through stubbed `pick_icon`/`rofi` and stubbed TUI prompts.
- Settings seams reuse `tests/control-center.sh` (sourced functions with
  `pick_icon` stub) and `tests/control-center-rofi.sh` (real argument build
  against a rofi stub); add search/registry and section tests there.
- Installer seams reuse `tests/menu.sh` (source `lib/menu.sh` with lib
  actions stubbed to record calls) and `tests/install-dry-run.sh` for the
  headless dry-run contract; extend them for wizard navigation, Back/Next,
  dry-run forwarding and summary output.
- Every new test carries a mutation check recorded in its task notes;
  visual acceptance defers to the user's live check after `./install.sh`.

## Out of Scope

- Quickshell migration (task 102); the settings shell stays rofi in this
  chain.
- Separate GTK/Python settings or installer applications.
- HyprMod features (Hyprland options, keybind selection, cursor) and any
  overlay format changes.
- Generic raw key-value/config editor for arbitrary files.
- File-override migration of repo writers (tasks 215-221).
- Arch-from-scratch installer (disk partitioning, base system, bootloader).

## Further Notes

- Interview decisions (2026-12-28): settings now B (evolve rofi control
  center, Quickshell later once polished); installer A (full-screen TUI
  wizard, no separate app); HyprMod boundary confirmed; state outside repo
  confirmed; consolidate existing settings before adding new options;
  module switches live in Modules, detailed pages stay in their sections;
  global Search settings confirmed; waybar/CLI deep links and thin UI layer
  confirmed.
- Existing task 226 (installer TUI styling) remains the styling baseline
  for the wizard; task 225 (shared rofi theme) remains the rofi styling
  baseline.
- Follow-up candidates outside this chain: absorbing `theme-menu` and
  `autostart.sh pick` into Settings once they have state helpers; per-module
  option expansion.
