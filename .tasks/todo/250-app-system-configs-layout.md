# Split, group, and consolidate app and system configs

Apply the 246 convention to remaining hand-written configs: apps (btop
286-line `.in`, mpv, micro, bat, ncdu, dolphinrc, superfile 133/96), fish
128, theming gtk/kde/qt, idle systemd unit, and system configs. Split the
ones that exceed the 246 budget with the tool's include support, group
options inside files, and consolidate files that are split where splitting
is not warranted.

- [ ] Work the 246 inventory rows for apps/system; split btop and other
      over-budget configs only where the tool supports includes; otherwise
      group/trim without behaviour change.
- [ ] Group sections inside each remaining file to the convention; tier
      order and dividers consistent across formats.
- [ ] Consolidate awkward scatter found in the inventory and place related
      configs in the same folder when the stow layout permits.
- [ ] Update tests noting exact config paths and any control-center file
      editor links.
- [ ] `make lint`, `./tests/run.sh` green; live check for the apps touched.

Notes: blocked by 246. Spec 245. Vendored/app-managed/generated files are
       excluded per inventory (for example Sleek user.css, vesktop
       settings.json, rendered matugen output). Check `tests/style.sh`
       CONFIGS list when adding or moving hand-written configs.
