# Opt-in system configuration

System-wide files live under /etc and change the whole machine, not just your
user. This repository installs them **only** when you ask for them: menu →
**3. System configuration** in `./install.sh` (or the First-time setup). The
stage runs with sudo and applies the files without per-file confirmation;
every replacement is backed up.

## How it works

The menu offers the whole list (**Everything**) or a single component. Then:

- The installer lists each file and its destination and applies them without
  asking. It asks no per-file questions; the one explicit choice about the
  kernel command line is `mitigations=off`: it disables CPU vulnerability
  mitigations (performance versus security), so it is never decided for you.
  Answering yes appends the option to the GRUB drop-in below (NVIDIA and
  hybrid profiles only). The services component separately shows its daemon
  checklist.
- The installer backs up every replaced file under
  `~/.dill-do-ts-backup/<timestamp>/` and journals it in that snapshot's
  manifest, so **Maintenance** → **Restore** can put it back. Restoring from
  the menu asks for a separate confirmation and uses sudo to restore only the
  `/etc` and `/usr/local` rows; home rows are restored as your desktop user.
  The manifest format and restore chain are in [concepts.md](concepts.md).
- The installer validates DNS files before they replace the live file; if
  validation fails, it puts the previous file back.
- After the files are installed, the installer applies them: it reloads
  systemd, starts zram if you installed it, enables cpupower if you chose
  it, restarts the DNS services if you changed DNS, applies the firewall
  policy with the services component, and reloads the udev rules and applies
  disk power settings when it installed them. Installing the GRUB or mkinitcpio
  files regenerates the boot configuration (`grub-mkconfig`,
  `mkinitcpio -P`). On failure, the installer warns but does not abort.

The GRUB, mkinitcpio, modprobe files and the WinTux GRUB theme are installed
only when the GPU profile is `nvidia` or `hybrid`; other profiles skip them.
The theme goes in together with the GRUB drop-in that enables it.
[concepts.md](concepts.md) defines the six GPU profiles and how they are detected.

The getty autologin drop-in logs your user in on tty1 automatically. The
installer works out which user that is (the `AUTOLOGIN_USER_ARG` override,
the sudo user, or your login name) and makes fish the login shell, so the
desktop starts from tty1.

## Components

The menu offers these components:

| Component | What it does |
|-----------|--------------|
| **DNS** | Pi-hole (ad-blocking DNS) + unbound (local recursive resolver), wired through NetworkManager and resolv.conf (the file that lists the DNS servers) |
| **zram** | Compressed swap device in RAM |
| **cpupower** | CPU frequency scaling governor |
| **System services** | Pick daemons to enable and start; apply a minimal UFW firewall policy (deny incoming, allow outgoing); optionally enable getty autologin; enable the Syncthing user service when Syncthing is installed |
| **pacman and makepkg** | Merge sensible defaults into pacman.conf and makepkg.conf: parallel downloads, build jobs |
| **GRUB and mkinitcpio** | Boot files: NVIDIA kernel flags, the WinTux GRUB theme and modprobe rules (nvidia and hybrid profiles only); the `mitigations=off` choice lands here |

The services step shows the full list; irqbalance (hardware interrupts) and
ananicy-cpp (process priorities) are preselected, the rest is opt-in.

The DNS component configures a Pi-hole you installed yourself: Pi-hole is
not in the package catalog, so install it first (see the Pi-hole
documentation), then run the DNS component.

**Everything** also installs ram-cache: page-cache and swap tuning
(`vm.swappiness = 1`, `vm.vfs_cache_pressure = 10`) for machines with a lot
of RAM. It has no dedicated menu entry.

**Everything** also installs the disk power files below under the `hdd`
component; it has no dedicated menu entry either.

## Disk power

Rotational disks (HDDs) spin down automatically after an idle period, so
they stay quiet and wear less. The system stage installs four files: a udev
rule that hands every rotational disk to a root helper, the helper itself, a
sudoers entry that lets your user run it without a password, and the config
it reads.

- The config is `/etc/dill-do-ts/hdd-power.conf`: one line per disk
  (`<by-id name> <enabled 0|1> <spindown timer 0..251>`) plus a `default`
  record for disks without their own line. The shipped default is timer
  242, which is 60 minutes.
- The timer follows the hdparm `-S` encoding: 1-240 are steps of 5 seconds,
  241-251 are units of 30 minutes (241 = 30 minutes, 242 = 60 minutes), 0
  disables spin-down.
- Disk identity is the stable `/dev/disk/by-id` name, so device renaming
  between boots never breaks a record.
- Privileges stay narrow: sudo allows only the helper binary, and the helper
  validates every argument before it calls hdparm (see
  [ADR 0001](adr/0001-hdd-power-privilege-boundary.md)).

## User overlay

HyprMod (`hyprmod`) is a GTK settings app for Hyprland. Its changes live in a
user overlay file, `~/.config/hypr/hyprland-gui.lua`, outside the repository.
The overlay loads after every dill-do-ts base file, so a setting changed in
HyprMod wins over the repo config and survives `./install.sh` and `git pull`.
HyprMod saves only the keys you change, so options you never touched keep
following the repo. The control center opens HyprMod and keeps only read-only
keybind diagnostics (its broken-bind check flags a combo bound more than once
across the base config and the overlay).

Precedence, lowest to highest:

1. dill-do-ts base: the module config files linked into `~/.config`
2. user overlay: `~/.config/hypr/hyprland-gui.lua`
3. runtime scripts and event callbacks

Recovery: overlay errors are not swallowed. If a change breaks the config,
rename the file and reload Hyprland:

```sh
mv ~/.config/hypr/hyprland-gui.lua ~/.config/hypr/hyprland-gui.lua.bak
hyprctl reload
```

The base config loads without the overlay.

Caveats:

- The overlay is outside git: there is no backup, and deleting the file loses
  your changes.
- HyprMod auto-saves after 800 ms, so an experiment becomes permanent at once.
- Applying a HyprMod profile replaces the whole managed file, binds included.
- Restart HyprMod after `./install.sh` or `git pull` so it sees the current
  base binds.
- Binds stack in Hyprland. HyprMod writes an unbind before each replacement
  bind, and unbind removes that combo from every submap.
- Window-rule last-wins is partial: opacity overrides cleanly, `no_blur` and
  static effects do not.
- HyprMod owns the cursor setting and takes precedence over nwg-look's cursor
  choice; nwg-look keeps GTK theming.

## Safety

- Every replaced file is backed up before it changes, and a file that fails
  validation after install is put back.
- Only the services you select are enabled and started.
- The kernel command line keeps its safe defaults; `mitigations=off` enters
  the GRUB drop-in only after you answer yes to the explicit question.
- The boot configuration is regenerated when the GRUB or mkinitcpio files are
  installed.
- Menu → **Maintenance** → **Doctor** runs a read-only health check.

## After installation

Check what you installed:

```bash
systemctl status irqbalance ananicy-cpp   # the services you enabled
sudo ufw status verbose                   # the firewall policy
sudo -n /usr/local/sbin/dill-do-ts-hdd-power status   # disk power states
```

For DNS, run menu → **Maintenance** → **DNS check**, or `pihole status` if
you installed Pi-hole.
