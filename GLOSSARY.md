# Dotfiles

Personal Arch Linux + Hyprland dotfiles; domain terms resolved here as they
come up (repo layout — task 185; HDD power — task 192 spec; idle on/off —
task 196 spec; user overlay — task 210 spec; file override — task 215 spec;
design system — task 222 spec).

## Language

### Idle

**Idle profile**:
The dim, lock, screen-off and suspend timeouts applied together for one power
source — battery or AC. _Avoid_: idle config, idle settings

**Idle stage**:
One of the four timeout-driven actions the idle daemon takes as inactivity
grows: dim, lock, screen-off, suspend. _Avoid_: idle step, listener

**State-file marker**:
A file under the dotfiles state directory whose presence alone carries state —
here `idle-disabled`: present = idle disabled, absent = enabled. The unit gate
and every reader consult the same file, so they cannot disagree.
_Avoid_: flag file, toggle file

**Gated unit**:
A systemd unit whose start is conditioned on a state-file marker
(`ConditionPathExists=!<marker>`), so systemd itself skips it while the feature
is disabled and nothing has to consult the state at login.
_Avoid_: conditional unit

### HDD power

**HDD**:
A whole block device whose sysfs rotational flag is 1 — the unit HDD power
management acts on.
_Avoid_: disk, hard drive

**Standby**:
The ATA low-power state with the spindle stopped; a disk reaches it when its
**spindown timer** expires or immediately through the power helper.
_Avoid_: spin-down, sleep

**Power state**:
One of active/idle, standby, sleeping, as reported for a disk by `hdparm -C`.

**Spindown timer**:
The per-disk idle period, in hdparm `-S` encoding, after which an **HDD**
enters **standby** on its own.
_Avoid_: timeout

**Drive identity**:
The stable `/dev/disk/by-id` name used as the key of every power-config
record, because device names shift between boots.
_Avoid_: device name

### OSD

**OSD**:
The swayosd on-screen overlay that briefly reports a change — volume,
brightness, media, lock state — as an icon plus progress. _Avoid_: popup,
toast, notification

### Install model

**Module**:
A directory under `modules/` whose plain files link into `$HOME` as one Stow
package; its `module.conf` declares the packages, services, dependencies and
extra symlinks it carries.
_Avoid_: dotfile bundle, package (in this repo a **Catalog entry** is the
package)

**Host**:
The kind of machine the installer targets — `desktop` or `laptop` — detected
from battery and chassis type, overridable with `HOST_NAME`.
_Avoid_: machine, system

**Host profile**:
The per-machine files under `hosts/<host>/` that adjust the universal base
install for one **Host**.
_Avoid_: host config, machine config

**GPU profile**:
The render stack the installer picks from detected hardware — `nvidia`,
`hybrid`, `amd`, `intel`, `vm`, `software` — which selects driver packages and
boot files.
_Avoid_: driver, GPU variant

Bare "profile" is ambiguous: say **GPU profile**, **Host profile** or
**Idle profile**.

**Catalog entry**:
One row of `packages/catalog.tsv`: a package plus its role, default and the
`host=`/`gpu=` gates that decide when the installer offers it.
_Avoid_: package row, catalog item

**Migration**:
A script `migrations/NNN-name.sh` that upgrades live state when the repo
`VERSION` advances; the number is the trigger version, applied once, before
configuration files are written.
_Avoid_: upgrade script, setup step

**Render**:
Writing a generated copy of a `.in` template into `$HOME`, with
`@PLACEHOLDER@` values resolved for this host.
_Avoid_: generate (matugen generates colors)

**Link**:
Making a repo file live in `$HOME` as a relative symlink through Stow, so an
edit in the repo is live immediately.
_Avoid_: copy, manual symlink

**User overlay**:
A layer of user-made configuration that lives outside the repo, loads after
the base **Module** files, and therefore wins over them while surviving
reinstalls and updates. HyprMod's managed file is its first instance.
_Avoid_: user config, personal overrides, local settings

**File override**:
A whole-file layer of user-made configuration outside the repo: when present
it replaces its base file everywhere that file is consumed; deleting it
returns the file to following the repo. Coarser than a **User overlay**,
which wins key by key. _Avoid_: local override, user layer

### Settings and installer

**Settings section**:
One of the six root categories of the Settings menu — Network, Display &
Sound, Appearance, Desktop, Modules, System. _Avoid_: tab, top-level page

**Settings action**:
One leaf entry in the Settings action registry, rendered in its section page
and in Search settings with its `Section › Page › Action` path; it shows live
state and either changes it or opens a page. _Avoid_: menu item, command

**Installer wizard**:
The full-screen step-by-step first-time setup inside `./install.sh`
(Profile → Packages → Configuration files → System → Kernel → Finish) that
drives the existing lib stages. _Avoid_: GUI installer, setup GUI

### System information

**System information view**:
A read-only summary of the running system and its main hardware, shown from
the Control Center. _Avoid_: system info window, system details

### Design system

**Island**:
A detached bar cluster on the transparent waybar window: opaque
`@surface_container`, radius 12, 4px padding, 16px apart (ADR 0013).
_Avoid_: tray, slab.

**Surface level**:
One step of the matugen surface stack (`surface`,
`surface_container`, `surface_container_high`, `surface_container_highest`)
that carries depth without shadows. Bar islands render `surface_container`
opaque (ADR 0013); every surface stays opaque. _Avoid_:
elevation, z-depth.

### Repo tooling

**Hook**:
A script in `hooks/` that runs on a git event in this repo, installed as a
symlink in `.git/hooks` by `make hooks`; nothing global.
_Avoid_: git hook (suggests global), husky

**Stub**:
A fake executable a test places on `PATH` to stand in for a real system tool;
it records its invocations so assertions run against the log.
_Avoid_: mock, fake
