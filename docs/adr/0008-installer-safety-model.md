# The installer is reversible: backups, dry-run, and confirmations gate every system change

`install.sh` touches packages, configs, services and the kernel, so its header
fixes a safety model: every replaced file is backed up under
`~/.dill-do-ts-backup/<timestamp>/`; `--dry-run` prints actions without changing
anything; `/etc` files apply without per-file confirmation but each one is
validated and the previous file is restored on failure; `mitigations=off` is
an explicit opt-in only; services and uninstalls run only after an
explicit confirmation.

One snapshot engine (`lib/snapshot.sh`) implements the model for install,
uninstall, and restore. Each mutating run writes one snapshot directory,
journals each path before changing it, and restore undoes the run chain from
the newest snapshot back to the chosen one.

## Evidence

- `install.sh` header, "Safety model:" comment, and the `usage()` text.
- `lib/menu.sh`: the uninstall confirmation prompts.
- `lib/snapshot.sh`: the shared manifest, payload, undo, and prune engine.
- `lib/restore.sh`, `lib/uninstall.sh`: snapshot-chain restore and journaled
  uninstall.
- git: `added8b` "feat(installer): add interactive installer with backups and
  dry-run".
