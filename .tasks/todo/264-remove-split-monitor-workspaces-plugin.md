# Remove the split-monitor-workspaces plugin from the repo

The native workspaces-split variant is the only workspace layout, so delete
the vendored split-monitor-workspaces plugin, its third-party notice, and
every mention and code path across the repo.

- [ ] Delete `modules/split-monitor-workspaces/` (plugin tree, `module.conf`,
      `LICENSE`, vendored `README.md`) and drop its row from
      `docs/modules.md` (regenerate via `scripts/modules-doc.sh`);
      `workspaces-split` stays as the sole variant.
- [ ] `modules/hypr/.config/hypr/workspaces.lua`: remove variant A (the
      `pcall(require, "plugins.split-monitor-workspaces")` detection and
      `smw.setup`), keep only the native per-monitor range logic, and drop
      plugin comments and the runtime symlink references.
- [ ] Installer: remove the `split-monitor-workspaces` plugin-link branch,
      `cleanup_split_monitor_plugin`, the `workspaces-plugin.conf` gate,
      the module-list variant checks and the `plugin` repo-only tail /
      skip paths in `lib/install.sh` when no other module uses them; remove
      `require_hypr_version` in `lib/common.sh` if nothing calls it; fix
      `lib/modules.sh` comments about the runtime plugin symlink. On an
      existing host, cleanup must also remove a stale
      `~/.config/hypr/plugins/split-monitor-workspaces` symlink (and the
      empty `plugins` dir if empty) and the
      `~/.local/state/dotfiles/workspaces-plugin.conf` state file, through
      the normal journaled backup path.
- [ ] Control center (`modules/control-center/.local/bin/dotfiles-control-center`)
      and its rofi Features page: remove `ws_plugin_link`,
      `workspaces_variant_toggle`, `workspaces_variant_label`, the
      "Use plugin workspaces" / "Use native workspaces" row and its
      dispatcher entry, and the `workspaces-plugin` feature state; check
      the Monitor layout rofi menu and the rest of the Features toggles have
      no plugin row or wording left.
- [ ] Clean remaining mentions: `THIRD_PARTY.md` vendored entry,
      `docs/agents/monitors-workspaces.md`,
      `docs/agents/tool-docs/hyprland.md`,
      `docs/agents/tool-docs/INVENTORY.md`, README.md/README.uk.md and any
      other doc, script, hook or config hit of `grep -rn -i
      'split-monitor\|split_monitor\|smw'` outside `.tasks/` and git-ignored
      `personal/`.
- [ ] Tests: delete `tests/split-monitor.sh` and `tests/hypr-version.sh`
      (plugin-only); update `tests/lua-binds.sh`, `tests/ws-binds.sh`,
      `tests/modules-select.sh`, `tests/stow-link.sh`,
      `tests/optional-modules.sh`, `tests/control-center.sh` to drop the
      plugin scenarios, keep the native workspace assertions and add
      absence checks where cheap; mutation check in notes; `make lint` and
      the matching `./tests/run.sh` suite green.

Facts:
- User decision 2026-12-28: remove the plugin variant from the repo
  completely, including rofi/control-center toggles and third-party license
  notices; "all mentions".
- Task 070 (unverified) is about this plugin and becomes obsolete once this
  lands: close it as superseded, no live plugin check needed.
- Known touch points from grep 2026-12-28: `lib/common.sh`,
  `lib/install.sh`, `lib/modules.sh`, `modules/hypr/.config/hypr/workspaces.lua`,
  `modules/control-center/.local/bin/dotfiles-control-center`,
  `modules/split-monitor-workspaces/`, `THIRD_PARTY.md`, `docs/modules.md`,
  `docs/agents/monitors-workspaces.md`, `docs/agents/tool-docs/hyprland.md`,
  `docs/agents/tool-docs/INVENTORY.md`, tests listed above.
- Task 229 (todo, hyprland decorations) mentions the plugin in its body;
  adjust its scope when this lands.
- `tests/hypr-version.sh` covers only the plugin version gate; confirm no
  other test/script calls `require_hypr_version` before deleting.
