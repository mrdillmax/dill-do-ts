# Make package management Arch-only and yay-only

Remove `apt`/`dnf` and `paru` support from package helpers and bootstrap; make
`pacman` and `yay` the only managed package tools with clear errors.

- [ ] `lib/packages.sh`: `package_manager` supports `pacman` only (no
  `apt-get`/`dnf`/`unknown` branches); remove the `apt`/`dnf` install cases.
  AUR installs use `yay` with `AUR_GPG_FLAGS` only; if `yay` is missing,
  print a clear warning naming `./bootstrap.sh` and the package list. Delete
  the `paru` helper branch and update the catalog header comment to `yay`.
- [ ] `lib/kernel.sh` `kernel_install_package` and `lib/cursor.sh`
  `cursor_install_package`: remove the `paru` branch; use `yay` only and die
  with a clear message when `yay` is absent.
- [ ] `bootstrap.sh`: check only `yay` (not `paru`); when missing, build
  `yay-bin`. Remove `--no-aur`/`SKIP_AUR` and all "AUR packages will be skipped"
  degraded branches: declining or failing the yay build is a fatal error with
  an actionable message. Update usage/comment text to mention only `yay`; keep
  `--dry-run`, `--yes`, `--no-packages`, `--skip-network`.
- [ ] Add `xdg-utils` to `packages/catalog.tsv` as a required `System` `pkg`
  row (`default=yes`, official repo) so `xdg-open` is always installed, and
  include it in the default `control-center` module `PACKAGES` (ticket 257
  owns the module change). Update `docs/modules.md` via
  `scripts/modules-doc.sh` if module packages change.
- [ ] Update repository docs that describe `yay`/`paru` preference or
  multi-distro package support (`docs/concepts.md`, repo-specific parts of
  `docs/agents/tool-docs/misc-tools.md`, `docs/agents/arch-wiki/aur-yay.md`,
  `pacman-keyring.md`, `docs/agents/tool-docs/INVENTORY.md`, `INDEX.md`,
  `packages/catalog.tsv`) so they state Arch + yay only.
- [ ] Tests: update `tests/packages.sh`, `tests/bootstrap.sh`, `tests/catalog.sh`
  and kernel/cursor coverage to stub `yay` only and assert `apt`/`dnf`/`paru`
  are not invoked, and assert `xdg-utils` is present as a default package;
  prove changed tests with mutation checks in notes.
- [ ] `make lint` and `./tests/run.sh packages bootstrap catalog install-dry-run`
  green.

Facts:
- Inventory items 4, 18, 19/21 helper references, 51, 54, 55, 56, 57, 58.
- `bootstrap.sh` currently offers `--no-aur`; tests use that flag to skip AUR
  in dry runs, so update the test invocation when removing it.
- Keep `yay` GPG flags in `lib/common.sh` (`AUR_GPG_FLAGS`).
