# Require sha256sum in script installers

Remove the `shasum` fallback from the hyprsnow and spicetify installers and
keep checksum verification mandatory.

- [ ] `scripts/install-hyprsnow.sh`: compute and check checksums with
  `sha256sum` only; remove `shasum -a 256` branches. If `sha256sum` is absent,
  die with a clear message naming `sha256sum`.
- [ ] `scripts/install-spicetify.sh`: same `sha256sum`-only change; keep the
  existing checksum-file discovery (`<archive>.sha256`, `checksums.txt`,
  `SHA256SUMS`, `sha256sums.txt`) and pinned fallback unchanged.
- [ ] Tests: update `tests/install-hyprsnow.sh` and
  `tests/install-spicetify.sh` to cover the primary checksum path and assert no
  `shasum` fallback; mutation checks in notes.
- [ ] `make lint` and `./tests/run.sh install-hyprsnow install-spicetify` green.

Facts:
- Inventory items 66 and 67; keep item 68 checksum-file discovery and item 59
  script package path checks.
- `sha256sum` is part of coreutils on Arch; no portability fallback is needed.
