# Whole-file overrides in the state directory carry repo-tool changes above the hosts base

Repo tools (mouse-tune, the workspaces editor, the monitor-layout watchdog,
monitor-profiles set-layout, the cursor picker) write user changes into
hosts/<host>/ files through stow symlinks or over live copies; ./install.sh
clobbers the live copies and the dirty tree blocks git pull. ADR 0010's user
overlay covers Hyprland options key by key only. Decided: a **File override**
layer — a flat `overrides/` directory under the state directory
(${XDG_STATE_HOME:-~/.local/state}/dill-do-ts) replaces whole hosts/<host>/
files; every consumer resolves through one helper (`override_source`,
`override_write`, `override_seed`, `override_publish`) at read time; writers
seed then write (the original `override_edit NAME` path-returning helper was
replaced during task 216 by `override_write` reading stdin so each write is
atomic);
publish is atomic and never writes through a stow symlink.

## Considered Options

- Copy-on-install apply pass: rejected — runtime consumers can re-publish the
  repo version over the published copy, `cp` through a stow symlink writes
  into the repo, and the next conflict prepass backs up and deletes the
  published file every install.
- Per-tool state files: rejected — five implementations of one concept; the
  glossary term would fork.
- Key-level merge for hosts files: rejected — fragile across formats;
  whole-file replacement is the honest granularity (HyprMod stays key-level
  for Hyprland options).

## Consequences

- A user who saves once stops receiving upstream tuning of that file;
  deleting the override restores repo tracking (effective at the next
  publish).
- Manual edits to other stow-linked module files remain uncovered — a known
  limitation, not solved here.
- Promotion to the repo is a documented manual `cp` + delete override +
  republish; scripts/sync.sh pull stays modules/-only.
- HyprMod edits monitors, workspace rules and the cursor theme, so it can
  shadow an override; repo tools warn on overlap and never edit the foreign
  file. Priority: for Hyprland options hyprland-gui.lua loads last and wins.
- An override appears only after an explicit user change (non-interactive
  defaults never seed one); the watchdog rollback deletes an override that did
  not exist before the trial change; the seed stores the base hash so the
  installer can warn on upstream drift; uninstall preserves overrides.

## Evidence

- lib/install.sh stow prepass: conflicts are backed up then deleted, never
  adopted; hosts files are copy_file'd to live at install.
- lib/dock.sh copies hosts/<host>/monitor-profiles.conf over the live file;
  mouse-tune.sh target_file() writes hosts/<host>/input.lua through the stow
  symlink; dill-do-ts-monitor-layout.sh restore_previous writes the repo file.
- External consultation verdict (relayed 2026-12-27): read-time resolver,
  flat layout, write redirection, migration rules.
