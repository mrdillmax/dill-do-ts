# Secondary clipboard live copy/paste fix

Make the secondary clipboard from task 172 actually work live on Hyprland
0.57.2: `Super+Ctrl+C` saves the current selection into
`~/.local/state/secondary-clipboard/slot` without changing the main clipboard,
and `Super+Ctrl+V` pastes the slot without overwriting the main clipboard or
adding an entry to cliphist history (`Super+V`). The implementation currently
passes mocked tests but fails live: the user reports copy still does not work
("щоб скопіювати треба нажати super ctrl c і потім ctrl c") and paste has
inserted stale slot content.

- [ ] Reproduce live before changing code: confirm whether the bind fires, log
      the script's inputs/outputs in `$XDG_RUNTIME_DIR`, and test
      `hyprctl dispatch 'hl.dsp.send_shortcut({ mods = "CTRL", key = "c" })'`
      manually while focused in the target browser/editor. Check key case
      (`"c"` vs `"C"`), whether `hyprctl activewindow -j | jq -r '.class'`
      matches the real app class, and whether the app's clipboard changes.
- [ ] Fix copy/paste in `modules/hypr/.local/bin/secondary-clipboard.sh` and
      `modules/hypr/.config/hypr/binds.lua` based on that evidence, not more
      mocked-only rewrites.
- [ ] Update `tests/secondary-clipboard.sh` and prove the changed assertions
      with mutation checks; run `make lint` and the binds tests.
- [ ] Live verify all task-172 checks in a browser/editor: fresh selection
      copied, different main clipboard preserved, slot pasted, no slot entry in
      `Super+V`, slot file survives re-login, cheatsheet lists both binds.

Facts / dead ends (2026-12-28):
- Task 172 is in `.tasks/unverified/` with commit `1b481c8`; its live check
  failed. Do not move it to done until this task passes or its checks are
  re-verified.
- The failed attempts touch `modules/hypr/.local/bin/secondary-clipboard.sh`,
  `modules/hypr/.config/hypr/binds.lua`, `tests/secondary-clipboard.sh`.
  They are committed only as a WIP checkpoint, not as a verified fix.
  Current tests: 21 passed, mutation checks passed; none of that proves the
  live Hyprland/keybinding path. `make lint` currently fails on unrelated
  untracked `lib/owned.sh` (SC2034), not on these files.
- Current script direction: copy locks, reads main clipboard, sends Ctrl+C via
  `hyprctl dispatch 'hl.dsp.send_shortcut({ mods = "CTRL", key = "c" })'` for
  non-terminals (primary selection for terminal classes), polls
  `wl-paste --no-newline --type text`, deletes the new newest cliphist entry,
  restores main clipboard with `wl-copy --sensitive`, writes the slot. Paste
  copies slot with `wl-copy --sensitive --type text/plain`, sends Ctrl+V via
  `hyprctl dispatch 'hl.dsp.send_shortcut({ mods = "CTRL", key = "v" })'`,
  sleeps 1, restores main. Both binds use `{ release = true }`; reload required
  with `hyprctl reload` before live testing.
- Dead end: typing slot text with `wtype` mangled text and triggered shortcuts;
  abandoned. A delayed manual `wtype -M ctrl -k v -m ctrl` worked in the
  browser, but the bound script path did not; key injection moved to Hyprland
  `send_shortcut`.
- External-model findings verified locally: `wl-copy --sensitive` sets
  `CLIPBOARD_STATE=sensitive`, which cliphist 0.7.0 `store` ignores; never
  restore an empty main clipboard with `wl-copy --clear` because cliphist
  0.7.0 deletes the last history item on `clear` (use an empty sensitive offer
  instead). `hyprctl eval 'return ...'` only builds a dispatcher; use
  `hyprctl dispatch 'hl.dsp.send_shortcut({ mods = "CTRL", key = "v" })'`
  (lowercase `v` documented working).
- Observed live during failure: slot contained stale `sensitive`, `wl-paste
  --primary` printed "Nothing is copied", main clipboard was left with
  `x-kde-passwordManagerHint` and some Hyprland text. This suggests either the
  script did not receive the new selection, the bind/script did not run as
  assumed, or `send_shortcut` Ctrl+C did not reach the focused app. Diagnose,
  do not guess.
- Live env: Hyprland 0.57.2, `wl-clipboard 2.3.0`, `cliphist 0.7.0`,
  `wtype 0.4`; script in `~/.local/bin` is a symlink into the repo, so edits
  apply immediately, but binds need `hyprctl reload`. The slot is
  `~/.local/state/secondary-clipboard/slot`.
- Repo rules: never run `install.sh` except `--dry-run`; do not stage unrelated
  dirty files (`install.sh`, `lib/install.sh`, `modules/hyprsnow/...`,
  `lib/owned.sh`, etc.); prove changed tests with mutation checks and record
  results in task notes; commit only after code-review.
