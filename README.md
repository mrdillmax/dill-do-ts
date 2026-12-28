# dill-do-ts

**English** | [Українська](README.uk.md)

<p align="center">
  <a href="https://github.com/mrdillmax/dill-do-ts/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/mrdillmax/dill-do-ts/ci.yml?branch=master&label=CI&style=flat-square&labelColor=261e19&color=b35f22" alt="CI"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/mrdillmax/dill-do-ts?label=license&style=flat-square&labelColor=261e19&color=b35f22" alt="License"></a>
</p>

![dill-do-ts banner: an Arch Linux desktop with Hyprland, waybar, rofi, fish, kitty, and an installer](docs/images/readme-banner.png)

dill-do-ts is a complete Arch Linux desktop. It ships the configuration for
Hyprland, waybar, rofi, fish, kitty, and the rest of the environment, plus the
installer that links those files into your home directory and installs the
programs they configure. It runs on desktops and laptops.

- **Tiling by default.** Hyprland manages windows, workspaces, and input from
  the keyboard. Apps that do not tile well get a float mode.
- **One installer.** `bootstrap.sh` prepares a fresh machine. `install.sh`
  opens a menu for packages, configuration, `/etc` files, and the kernel.
- **Colour from your wallpaper.** matugen generates one palette from the
  current wallpaper and applies it across waybar, rofi, kitty, dunst, Firefox,
  and the other themed surfaces.
- **Reversible changes.** The installer journals each path before it changes
  it and backs up every replaced file under `~/.dill-do-ts-backup/`. Restore
  and uninstall read the same snapshots.

![Desktop preview split diagonally between the dark Amber theme and the light Daylight theme](docs/images/readme-themes.gif)

## What you get

| Area | What it covers |
|------|----------------|
| Windows | Tiling layouts, ten workspaces per monitor, split resize and move with Super + drag, and float mode for dialogs, video, and tools that need free placement. |
| Bar | Detached waybar islands for workspaces, battery, CPU, RAM, temperature, media, volume, network, Bluetooth, updates, notifications, tray, and clock. |
| Launcher and settings | rofi for apps, commands, and windows, plus a control center for monitors, input, cursor, wallpaper and theme, autostart, idle behaviour, lid switch, game mode, monitor profiles, and the keybind cheatsheet. |
| Session | uwsm starts Hyprland with the right environment. fish is the login shell with the tide prompt. kitty, Firefox, superfile (`spf`), and btop cover everyday work. |
| Tools | Clipboard history with cliphist and a secondary clipboard buffer, screenshots with grim and swappy, a colour picker, a calculator, and a screen recorder. |
| Optional extras | Pi-hole DNS, Syncthing, a UFW firewall, and game tools: Steam, MangoHud, and gamescope. |
| Machine profiles | Host detection for `desktop` and `laptop`; GPU profiles for `nvidia`, `amd`, `intel`, `hybrid`, `vm`, and `software`; 270+ packages in 20 categories chosen during installation. |

## Quick start

### Fresh machine

Clone the repository and run the bootstrap script. It installs the tools the
installer needs, builds `yay-bin` when no AUR helper exists, and opens the
installer menu:

```bash
git clone https://github.com/mrdillmax/dill-do-ts ~/dill-do-ts
cd ~/dill-do-ts
./bootstrap.sh
```

The bootstrap asks before it installs packages or builds the AUR helper. To
start from a blank disk, follow the [Arch install guide](docs/arch-install.md).

### Existing Arch system

Open the menu directly. Start with a dry run to see every action without
changing the system:

```bash
./install.sh --dry-run
./install.sh
```

Choose **First-time setup**. It walks through four stages. The first two ask
what to install: packages, then configuration files. The last two apply the
system settings and kernel stage without per-file confirmation. The installer
backs up every replaced file under `~/.dill-do-ts-backup/` before it changes.

When the setup finishes, reboot and sign in as your user. Fish is set as the
login shell, so the Hyprland session starts on its own. Then install the fish
prompt plugins:

```bash
fish -c 'fisher update'
```

## Daily use

The **Super** key (the Windows key) is the main modifier. The full keybind
list is in the cheatsheet: **Super + Shift + K**.

| Action | Keys |
|--------|------|
| Launch an application | Super + R |
| Control center | Super + Space |
| Terminal | Super + T |
| Files | Super + E |
| Close window | Super + Q |
| Clipboard history | Super + V |
| Copy selection to secondary buffer | Super + Ctrl + C |
| Paste secondary buffer | Super + Ctrl + V |
| Screenshot area | Super + S |
| Screenshot and edit | Super + Shift + S |
| Lock screen | Super + L |
| Power menu | Super + Escape |
| Workspace 1 to 10 | Super + 1 to 0 |
| Move window to workspace | Super + Shift + 1 to 0 |
| Focus window by direction | Super + arrow |
| Move or resize window | Super + left-drag or right-drag |
| Volume and brightness | dedicated media keys |

## Change things later

- **Install and system changes** run from `./install.sh`.
- **Daily settings** live in the rofi control center, opened with
  **Super + Space**.

The `./install.sh` menu has these entries:

- **Profile**: choose the host (`desktop` or `laptop`) and GPU profile
  (`nvidia`, `amd`, `intel`, `hybrid`, `vm`, `software`).
- **1. Packages**: choose categories and applications from the catalog.
- **2. Configuration files**: relink the configuration after you edit the
  repository and enable the user services the modules need.
- **3. System configuration**: opt-in files under `/etc` for DNS, zram,
  services, firewall, and GRUB or mkinitcpio boot files. This entry needs
  sudo. It replaces files without per-file confirmation and backs up every
  replacement. The `mitigations=off` kernel option is an explicit choice, and
  the services step asks which daemons to enable. See
  [docs/system.md](docs/system.md).
- **4. Kernel**: detect the CPU level and install a matching kernel.
- **Maintenance**: run the doctor health check and DNS check, restore a
  backup, remove installed modules, uninstall everything, sync live changes
  back to the repository, and install the git pre-commit hook.

### Daily settings

Change day-to-day settings in the rofi control center: press **Super + Space**.
The **Configuration** section covers monitor layout, mouse and touchpad,
cursor, wallpaper and theme, autostart, idle behaviour, lid switch (laptop
only), game mode, monitor profiles, and the keybind cheatsheet.

## Repository layout

| Path | Contents |
|------|----------|
| `install.sh` | Interactive installer with `--dry-run` and `--help`. |
| `bootstrap.sh` | Fresh-machine prerequisites, then the installer. |
| `Makefile` | Developer targets: `lint`, `test`, `check`, `audit`, `doctor`, and `hooks`. |
| `lib/` | Shared installer functions. |
| `modules/<name>/` | One module each: `module.conf` plus the files linked into `$HOME`. |
| `hosts/<host>/` | Per-host monitors, input, appearance, and environment. |
| `profiles/gpu/` | GPU profile templates. |
| `system/` | Opt-in `/etc` files from **3. System configuration**. |
| `packages/catalog.tsv` | Package catalog. |
| `scripts/` | Maintenance scripts: doctor, sync, DNS check, and others. |
| `hooks/` | Git pre-commit hook; install it with `make hooks`. |
| `tests/` | Shell test suite. |
| `assets/` | Cursor themes and the example wallpaper. |

## FAQ

**Can I use this on a laptop?**

Yes. Choose the `laptop` host under **Profile** in the menu. It adds lid
handling and battery warnings.

**Does it work without internet?**

The installer needs pacman and AUR access to download packages. AUR is the
Arch User Repository, the community package collection. The configuration
files live in this repository. Most features work offline after installation.

**How do I switch back to another shell?**

Run `chsh -s /bin/bash` (or `/bin/zsh`). The fish configuration lives only in
`~/.config/fish/` and `~/.local/share/fish/`.

**Is it safe to run with sudo?**

Only the `/etc` files need sudo, through **3. System configuration**. The
installer backs up every replaced file under
`~/.dill-do-ts-backup/<timestamp>/`, validates each file after installation,
and restores the previous file on failure. The `mitigations=off` kernel option
is never a default. The installer enables and starts only the services you
select. It regenerates the boot configuration (GRUB and initramfs) when you
install the GRUB or mkinitcpio files and after the kernel step installs a new
kernel.

## Documentation

- [Arch install guide](docs/arch-install.md): from a blank disk to this desktop.
- [Module reference](docs/modules.md): what each module contains.
- [System configuration](docs/system.md): the optional `/etc` files.
- [Concepts](docs/concepts.md): GPU and host profiles, updates, backups.
- [Architecture](docs/architecture.md): how the pieces fit together and the make targets.
- [Authoring and mechanics](docs/authoring.md): add modules and tests; repo mechanics.
- [Third-party licenses](THIRD_PARTY.md).

MIT License. See [LICENSE](LICENSE).
