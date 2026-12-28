# Remove legacy wallpaper.path state and migration

`~/.local/state/dotfiles/theme.conf` is the only wallpaper state now that the
migration is complete. Delete the dead `~/.config/hypr/wallpaper.path` mirror
and all fallback reads/writes around it while keeping first-run default
wallpaper behavior.

- [ ] `lib/wallpaper.sh`: remove `wallpaper_state_file` and
  `wallpaper_from_state`; `wallpaper_current_image` reads `theme.conf`
  (`wallpaper=`) only. Rework `install_default_wallpaper` so it checks the
  recorded wallpaper from `theme.conf` (replacing a dangling/missing record),
  keeps an existing valid choice, and records the default by updating/creating
  `theme.conf` with `wallpaper=<dest>` without clobbering other keys. Keep
  snapshot journaling of the state file and the installed example asset.
- [ ] `lib/theme.sh`: `theme_wallpaper_path` reads the `wallpaper=` line of
  `theme.conf` only; remove the `wallpaper.path` and `colors.lua` fallback and
  update the header comment. Missing/mangled state still warns and skips
  theme generation as before.
- [ ] `modules/theme-menu/.local/bin/theme-menu.sh`: remove
  `wallpaper_from_hypr` and the `colors.lua`/`wallpaper.path` fallback, always
  read/write `theme.conf`; remove `sync_wallpaper_path` and its call. Keep the
  CLI options, `--print`, `--wallpaper-only`, `--apply` behavior and headers
  consistent.
- [ ] `modules/control-center/.local/bin/dotfiles-control-center`: remove the
  `wallpaper.path` fallback in `wallpaper_current_image` (ticket 257 also
  touches this file; keep the change consistent).
- [ ] `scripts/doctor.sh`: check the wallpaper from `theme.conf` instead of
  `wallpaper.path`/`colors.lua`; keep the clear ok/warn/note outcomes.
- [ ] `lib/owned.sh`: remove `wallpaper.path` from `owned_seed_list` and
  `owned_is_known_generated`; verify adoption/install behavior for an existing
  legacy file does not treat it as a link conflict.
- [ ] Update docs (`docs/architecture.md`, `docs/agents/tool-docs/matugen.md`,
  `docs/agents/tool-docs/INDEX.md`) to describe `theme.conf` as the sole
  wallpaper state.
- [ ] Tests: update `tests/wallpaper.sh` (no fallback to `wallpaper.path`;
  default wallpaper seeds `theme.conf` and preserves choices/keys),
  `tests/snapshot.sh` (state journaling uses `theme.conf`, no
  `wallpaper.path`), `tests/theme.sh`, `tests/control-center.sh`, doctor tests
  and any other tests referencing `wallpaper.path`; assert the old path and
  `colors.lua` fallback strings are gone. Prove changed tests with mutation
  checks in notes.
- [ ] `make lint` and matching wallpaper/theme/snapshot/control-center/doctor
  tests green.

Facts:
- Inventory item 44 was accepted as removal after the user clarified migrations
  are already done and the legacy mirror is dead code.
- `lib/wallpaper.sh`'s `install_default_wallpaper` is called by
  `lib/install.sh` before `generate_theme_if_possible`; both must agree that
  `theme.conf` is the source of truth so a fresh install still gets colors from
  the default wallpaper.
- `tests/snapshot.sh` currently uses `wallpaper.path` as a generated-state
  journal fixture; replace with `theme.conf` (or another tracked generated
  state file) while keeping the restore assertions.
- `lib/owned.sh` is also modified by task 252/other concurrent work; preserve
  unrelated changes.
