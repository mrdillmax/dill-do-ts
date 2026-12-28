# Concepts

This page explains four things the install walkthrough does not cover: how the
installer picks your GPU profile, how host profiles tailor the install, how to
keep the system updated, and how backups let you recover files. The install
steps are in [arch-install.md](arch-install.md); the `/etc` layer is in
[system.md](system.md).

## GPU profiles

The installer picks a GPU profile to choose the render stack and the driver
packages it offers. `detect_gpu_profile` (in `lib/monitors.sh`) works it out:
`systemd-detect-virt` inside a virtual machine gives `vm`; otherwise it scans
`lspci` for VGA, 3D and display controllers. The **Profile** menu entry (or the
`GPU_PROFILE` environment variable) overrides the result.

The six profiles, and what `profiles/gpu/<profile>/env` exports:

| Profile | Picked when | Render stack |
|---------|-------------|--------------|
| `nvidia` | one NVIDIA GPU | proprietary NVIDIA backend |
| `hybrid` | NVIDIA plus an AMD or Intel iGPU | iGPU renders, NVIDIA on demand (PRIME offload) |
| `amd` | one AMD GPU | Mesa (radeonsi) |
| `intel` | one Intel GPU | Mesa (iHD) |
| `vm` | running inside a VM | virtio-gpu, no vendor variables |
| `software` | nothing detected | llvmpipe software rendering (debugging only) |

The profile also gates what you are offered. The GRUB/mkinitcpio boot files and
the WinTux theme install only for `nvidia` and `hybrid` (see [system.md](system.md)),
and catalog packages with a `gpu` column — the NVIDIA drivers, `nvtop` — appear
only on the matching profiles.

### Choosing an NVIDIA driver

The Drivers category offers two NVIDIA families. Both are opt-in and only shown
on the `nvidia` and `hybrid` profiles:

- `nvidia-open`, `nvidia-open-dkms`, `nvidia-open-lts` come from the official
  repositories (extra) and use the open kernel modules. The open modules need a
  Turing (RTX 20xx / GTX 1650) or newer GPU.
- `nvidia-580xx-*`, and the older `nvidia-470xx-dkms`, `nvidia-390xx-dkms` and
  `nvidia-340xx-dkms`, come from the Arch User Repository (AUR) and use the
  proprietary kernel modules. They are for GPUs the open modules no longer
  support — Maxwell, Pascal and Volta (GTX 10xx and older).

This repository installs `linux-lts` or a xanmod kernel (chosen by CPU level),
not the stock `linux`, so prefer a `-dkms` package: it builds the module against
whichever kernel you boot. `nvidia-open-lts` targets `linux-lts`, while
`nvidia-open` targets the stock kernel. Packages that are not in the official
repositories install through an AUR helper (`yay` or `paru`); the `aur` column
in `packages/catalog.tsv` marks them.

## Host profiles

A host profile tailors the install to the kind of machine you are on.
`detect_host_type` (in `lib/monitors.sh`) works it out: a battery under
`/sys/class/power_supply/BAT*` or a laptop-class chassis type gives `laptop`,
anything else gives `desktop`. The `HOST_NAME` environment variable overrides
the result. Only `hosts/desktop` and `hosts/laptop` exist; the installer stops
on any other name.

Each `hosts/<host>/` directory holds the per-machine files, layered over the
defaults the installer sets:

| File | What it sets |
|------|--------------|
| `appearance.conf`, `control-center.conf` | fonts, icons, theme and the control-center keybind |
| `input.lua` | the Hyprland input and gesture config (`~/.config/hypr/input.lua`) |
| `env-hyprland` | Hyprland-only variables, appended to `~/.config/uwsm/env-hyprland` |
| `monitors.conf.sh` | the saved monitor layout (written by the control center) |
| `cursor.conf`, `monitor-profiles.conf` | cursor theme and dock/external-display profiles |

The catalog follows the same split. A package row marked `host=laptop`
(brightness control, power profiles) is offered only on a laptop; `host=any`
rows appear everywhere. The base configuration applies to every machine, and the
host profile adjusts it.

## Updating the system

Arch is a rolling release. Update with `sudo pacman -Syu`; never run a bare
`-Sy`, which can leave a partial upgrade. Before upgrading, check the
[Arch Linux news](https://archlinux.org/news/) for updates that need manual
action. The `informant` package, installed by default, enforces this: its pacman
hook holds upgrades until you have read the news since your last update.

Two indicators keep update state visible:

- The waybar update badge (`waybar-update.sh`) combines the pacman, AUR and
  dill-do-ts-behind counts. A daily timer refreshes it, and clicking it opens one
  terminal that pulls the repository and updates the system.
- The control center's update check (`dill-do-ts-update-check.sh`) reports whether
  your installed dill-do-ts are behind GitHub. It is read-only.

System upgrades stay manual: run `pacman -Syu` and your AUR helper yourself.

## Backup and restore

Each mutating install, uninstall, or restore run journals into one snapshot
directory under `~/.dill-do-ts-backup/<timestamp>/`. A home file `~/.config/hypr/x` is
mirrored at `~/.dill-do-ts-backup/<timestamp>/.config/hypr/x`, and an `/etc` file
`/etc/foo` at `.../<timestamp>/etc/foo`. Two runs in the same second get a
numeric suffix instead of sharing a directory.

Each snapshot holds a `manifest.tsv` with an `op<TAB>path<TAB>type<TAB>backup`
header. Rows stay in operation order and record one of three operations:

- `moved` — the path existed before the run; `backup` is the saved payload.
- `created` — the path was absent before the run; `backup` is `-`.
- `detached-link` — a symlinked parent directory was replaced by a real
  directory; the payload is the original symlink.

`type` is `file`, `dir`, or `symlink`. The row is written before the filesystem
change, and the first row for a path wins for the rest of the run. Old
`target<TAB>backup` manifests remain readable as `moved` rows, with the type
inferred from the payload. Snapshot metadata also journals `managed.tsv` rows
added or removed by the run.

Generated files are journaled before they are written: matugen outputs from
the installed matugen config, the wallpaper state file, monitor layouts,
overrides, and system files. That keeps a restore exact for files the
installer does not copy directly from the repository.

Menu → **Maintenance** → **Restore** lists the snapshots (date, file count,
modules). **List backups** picks from them, or **Restore one** asks for a date.
Choosing snapshot X undoes every install or uninstall run from the newest back
to X, newest first, so two installs return the tree that existed before the
first one. Runs already undone are skipped on later restores, and a module
filter undoes only matching paths. Restore first checks that every selected
payload is present, shows a diff, and asks before writing. It saves the current
state as a marked pre-restore snapshot first, so a restore is itself
reversible; that safety snapshot is excluded from the undo chain.

A restore removes created and replaced paths deepest-first, then puts originals
back parents-first so a directory payload is never copied inside itself. If
the last change of an interrupted run never happened (the live file already
equals the payload, or a created path is absent), restore skips it quietly.
A non-empty created directory is kept with a warning so program state inside
it is not lost, and restore continues with the remaining paths. After a
restore, `managed.tsv` drops rows added by undone runs and restores rows those
runs removed.

System files under `/etc` and `/usr/local` are part of the same restore. When
you restore as your desktop user, the menu asks for a separate confirmation and
runs a root process that restores only those system rows; your home rows stay
with the desktop user. Under root, home rows are skipped with a reminder to run
the restore as the user. The `/etc` restore does not depend on any extra flag
or environment variable. Empty snapshots left behind by runs that changed
nothing are pruned automatically; old snapshots stay readable across upgrades.
