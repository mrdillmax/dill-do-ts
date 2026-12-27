# A user overlay file outside the repo carries user changes above the dotfiles base

HyprMod's managed file `hyprland-gui.lua` lives outside the repo and loads
last in the Hyprland config, so user changes win over the base fragments and
survive install.sh and git pull, while untouched options keep following the
repo. Bind editing moves to HyprMod: the cheatsheet keeps read-only
diagnostics plus duplicate-combo detection, because two editors writing
different layers disagree (binds stack; an overlay bind without an unbind
double-fires next to a later repo bind).

A prior analysis (task 092) judged "HyprMod external GUI" NOT A FIT while the
control center covered settings; this decision supersedes that verdict with an
explicit boundary: HyprMod owns Hyprland options and the cursor, the control
center keeps module toggles and diagnostics, nwg-look keeps GTK theming.

## Considered Options

- In-place edits through the stow symlinks (the cheatsheet model): rejected —
  user changes land in the repo working tree and collide with updates.
- Letting HyprMod's first-run setup inject the include: rejected — its text
  fallback misses pcall(dofile, …) and its write path (os.replace on the
  unresolved path) would replace the stow symlink with a regular file.
- Rewriting binds-cheatsheet to edit the overlay: deferred to a later task.

## Consequences

- The overlay is outside git: it survives updates but has no backup; recovery
  from a bad save is renaming it and reloading (documented).
- A repo bind added later on a combo the overlay already binds double-fires
  until HyprMod's next save; the broken-bind check flags duplicates.

## Evidence

- modules/hypr/.config/hypr/hyprland.lua: section load order ends with window
  rules; the existing user-layer precedent is the mouse-tuner override loaded
  after the input defaults.
- Upstream hyprmod@main: hyprmod/core/setup.py (require-form detection
  regexes; os.replace include write), hyprmod/binds/override_state.py (unbind
  emitted before replacement binds), hyprmod/core/config.py (managed path,
  touched-keys-only save).
- .tasks/unverified/092-analyze-ml4w-dotfiles.md: the earlier NOT A FIT verdict.
