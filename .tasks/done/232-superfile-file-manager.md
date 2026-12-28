# Superfile file manager as primary

Configure superfile (spf) as the primary file manager in the repo's visual
language (DESIGN.md), replacing dolphin on the Hyprland file-manager bind and
dropping the earlier yazi experiment.

Design authority: DESIGN.md sections 2-7 and 11. Existing unrelated work in
`.tasks/doing/231-waybar-rework-islands.md` and modified files stay untouched.

- [x] `modules/superfile`: upstream-shaped `config.toml`, `hotkeys.toml`,
      module.conf.
- [x] Matugen template and registry entry: superfile `theme/matugen.toml`,
      palette roles only, no literal hex.
- [x] Fish integration: `spf` cd-on-quit wrapper.
- [x] Hyprland file manager bind opens `kitty spf` instead of dolphin.
- [x] Package catalog: superfile main role, metadata/preview helper packages.
- [x] THIRD_PARTY.md attribution for adapted superfile files.
- [x] `tests/superfile.sh`; lint, matching tests, make check, review, commit.

---
date: 2026-12-28
commit: `b681f90` + `7d91da2` + `83a7825`
files: `modules/superfile/.config/superfile/config.toml modules/superfile/.config/superfile/hotkeys.toml modules/superfile/module.conf modules/superfile/.local/share/applications/superfile.desktop modules/matugen/.config/matugen/templates/superfile.theme.toml modules/matugen/.config/matugen/templates/ncdu-palette.env modules/matugen/.config/matugen/config.toml.in modules/fish/.config/fish/config.fish modules/hypr/.config/hypr/hyprland.lua modules/apps/.config/bat/config modules/apps/.config/ncdu/config modules/apps/.local/bin/ncdu lib/desktop.sh packages/catalog.tsv README.md README.uk.md THIRD_PARTY.md docs/modules.md tests/style.sh tests/superfile.sh tests/desktop.sh tests/ncdu.sh`
check: After ./install.sh and a Hyprland reload: SUPER+E opens kitty spf; in spf e opens files in micro, Enter opens images in imv, audio/video in mpv, office docs in LibreOffice, pdf in Firefox, archives in Ark; exiting spf from another directory changes the fish shell to that directory; the matugen theme applies after the palette is regenerated.
done: Superfile replaces dolphin as the primary terminal file manager with matugen theming, bat/ncdu theming and fish wrappers.
notes: User dropped yazi (disliked it) after it was built and chose superfile as the main file manager instead of dolphin. Installed versions: superfile 1.6.1-1. Upstream snapshot /tmp/opencode/superfile 0352cc5.
  Implemented superfile only (yazi module/files removed; catalog yazi row back to alt/no). config.toml editor=micro, [open_with] images imv, audio/video mpv, office libreoffice, pdf firefox, archives ark; matugen theme superfile.theme.toml; fish spf wrapper; Hyprland fileManager="kitty spf"; README updated; THIRD_PARTY updated.
  Tests green: ./tests/run.sh superfile style configs third-party catalog fish-autologin binds-broken hypr-zoom theme-templates install-dry-run; make lint ok; scripts/doctor.sh 55 OK 0 FAIL. Earlier full make check failed only pre-existing WIP failures (tests/control-center.sh, tests/doctor-waybar-reload.sh, tests/waybar-monitor.sh); its doctor yazi:resvg failure disappeared after removing yazi.
  Mutation checks on final tests/superfile.sh: red with cd_on_quit=false and with fileManager reverted to dolphin; restored exact, green again. docs/modules.md regenerated includes unrelated waybar ttc-iosevka-aile line from task 231 WIP: committed version has only superfile row; working tree keeps regenerated file so style stays green.
