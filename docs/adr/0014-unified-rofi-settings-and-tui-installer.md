# Unified rofi settings and a TUI installer wizard

Settings stay a rofi shell over existing module helpers/state, and the
dotfiles installer stays a terminal wizard built on the existing `lib/`
stages — no separate GTK/Python applications. Decided 2026-12-28 with the
user, knowing the UI layer is planned to migrate to Quickshell later.

## Context

The desktop owner wants phone-like unified settings (one entry point, clear
sections, live state, search) and a serious installer. The repo currently
has ten flat rofi Control Center tabs plus separate menus; the installer is
a flat gum menu. HyprMod already owns Hyprland options, keybinds and cursor
through a user overlay (ADR 0010), so settings must not duplicate it.

## Considered Options

- **GTK4/libadwaita settings and installer apps (Python, like
  hypr-float-titlebar.py)**: rejected. The owner called the separate-app
  approach garbage, wants no more standalone apps, and plans a full
  Quickshell UI layer later, so new GTK code would be thrown away.
- **Quickshell now**: deferred to task 102; settings and installer first
  need the consolidated behaviour and state model.
- **Rofi settings shell + terminal TUI installer wizard**: chosen. It needs
  no new dependencies, builds on tested helpers and `lib/tui.sh`, and keeps
  logic below the UI shell.

## Decision

- `dotfiles-control-center` becomes one Settings menu with six sections
  (Network, Display & Sound, Appearance, Desktop, Modules, System), a single
  action registry, live state rows, and a `Search settings…` flat index with
  section paths. Hyprland rows launch HyprMod; never duplicate its options,
  keybinds or cursor controls. Settings write only outside the repo (state
  files, generated config, overlays/overrides), consistent with ADR
  0010/0011.
- `./install.sh` becomes a full-screen TUI wizard (Profile → Packages →
  Configuration files → System → Kernel → Finish) with Back/Next/Cancel,
  progress, summary and a Maintenance hub, driving the existing `lib/`
  stage functions in-process. `--dry-run` stays a headless preview. No GUI
  toolkit or Python app is added.

## Consequences

- New settings pages must register their actions once and derive rows and
  search results from that registry; a later Quickshell UI can replace the
  rofi shell while reusing helpers/state.
- The installer's behaviour stays in testable `lib/` functions and
  `lib/tui.sh`; `lib/menu.sh` becomes the wizard shell, and the old flat
  main menu disappears.
- No visual screenshots of a new app are needed; rofi/TUI checks use the
  existing stubbed tests and the user's live verification after
  `./install.sh`.
- Module toggles have one home (Modules); detail pages keep settings only.
