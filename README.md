<div align="center">

# Ararya Shell

**A complete, animated desktop shell for [Hyprland](https://hypr.land), built with [Quickshell](https://quickshell.org).**

[![Release](https://img.shields.io/github/v/release/Araryarch67/Ararya-Shell?style=flat-square&color=bac3ff&labelColor=121318)](https://github.com/Araryarch67/Ararya-Shell/releases/latest)
[![Fresh install](https://img.shields.io/github/actions/workflow/status/Araryarch67/Ararya-Shell/install.yml?branch=main&style=flat-square&label=fresh%20install&labelColor=121318)](https://github.com/Araryarch67/Ararya-Shell/actions/workflows/install.yml)
[![License](https://img.shields.io/github/license/Araryarch67/Ararya-Shell?style=flat-square&color=bac3ff&labelColor=121318)](LICENSE)

[Installation](#installation) · [Does it work on my system?](#does-it-work-on-my-system) · [Features](#features) · [Apps](#apps) · [Shortcuts](#shortcuts) · [Privacy](#privacy-and-security) · [Help](#help) · [Changelog](CHANGELOG.md)



https://github.com/user-attachments/assets/d70d96c6-5804-436a-a400-bb5a565accf0

</div>

## Overview

Ararya Shell turns Hyprland into a full desktop. It has a bar, a launcher, a dashboard and a lock screen, settings for the whole computer,
and fourteen apps for the things you would otherwise do in a terminal. Everything shares one look, which follows your wallpaper or a fixed theme, also in
Dolphin, Firefox, VLC, kitty, Neovim, btop, htop, and GTK and Qt apps.

It is made on Arch Linux and can be tried on [many other systems](#does-it-work-on-my-system).

The theme behind it is an arcade after closing time: Pac-Man shows your workspaces, and Rara, a small ghost, looks after the place.

## Features

### Desktop

![The desktop with a terminal and the file manager](docs/desktop.jpg)

- **Bar** on any side of the screen, with workspaces, the open window, status icons and the tray.
- **Launcher** for apps, files, sums, units, currencies, commands and emoji.
- **Dashboard** with calendar, media, lyrics, how busy the computer is, and quick actions.
- **Workspace overview** with live windows and search.
- **Notification center** grouped by app, with replies and a do not disturb that ends by itself.
- **Screen tools**: screenshots with drawing, text recognition, color picker, screen recorder and clipboard history.
- **USB drives and memory cards** announce themselves with Open and Eject, and stay in the bar until it is safe to pull them out.
- **Quick Look**: `Space` in the file manager shows pictures, videos, music, PDFs, text, archives and fonts without opening them.
- **System dialogs**: password prompts, file choosers, screen sharing and the lock screen in the same style.
- **Touchpad gestures and screen edges** for volume, brightness, power, workspaces and the launcher.

| Dashboard | Launcher |
| :---: | :---: |
| ![Dashboard](docs/dashboard.jpg) | ![Launcher](docs/launcher.jpg) |
| **Workspace overview** | **Lock screen** |
| ![Workspace overview](docs/overview.jpg) | ![Lock screen](docs/lock.jpg) |

### Appearance

- **Colors from your wallpaper** in ten styles, or one of 15 fixed themes: Catppuccin, Everblush, Everforest, Gruvbox, Tokyo Night, Nord, Rosé Pine, Dracula, Kanagawa and One Dark.
- **Four bar layouts**: left, bottom, right and top. Panels and notifications follow.
- **Wallpaper styles**: any wallpaper as ASCII art, Pac-Man, dots, pixels, bricks, dither, lines or diamonds, in its own colors or those of the theme. It can move too: twinkle, rain or wave.
- **Moving wallpapers** from videos and GIFs, which pause behind a full screen, while locked and on battery.
- **Audio visualizer**, mouse cursors, fonts, and a switch that reduces motion.

![One click changes the colors everywhere](docs/themes.jpg)

![The bar on the left, at the top, on the right and at the bottom](docs/bars.jpg)

### Settings

- **Check-up** finds common problems with screen sharing, sleep, NVIDIA, sound, Bluetooth and more. Most come with a button that repairs them.
- **Displays**: arrange screens by dragging, with resolution, refresh rate, scale and HDR. Changes undo themselves unless you confirm.
- **Network**: Wi-Fi, campus and office networks (WPA Enterprise, eduroam), hotspot, VPN and DNS.
- **Printers**: found on the network or a cable and added without a driver, with a test page and what is waiting.
- **Network folders**: open those of Windows, a NAS or a server, and share your own with a password.
- **Startup apps**: what starts when you log in, with a switch for each.
- **Drivers**: missing graphics drivers, the right card for games and video, CUDA and Intel NPUs.
- **Hyprland**: its options, shortcuts, window rules and animations, without editing files.

| Colors | Check-up |
| :---: | :---: |
| ![Colors](docs/colors.jpg) | ![Check-up](docs/checkup.jpg) |
| **Displays** | **First start** |
| ![Displays](docs/displays.jpg) | ![Welcome](docs/welcome.jpg) |

## Apps

`Super + H` opens **Ararya Hub** with every app, the quick tools and all settings in one window. Type to search, and press `Enter` to open the first result.

| App | What it does |
| --- | --- |
| **Settings** | Everything about the computer and the shell without editing files: Wi-Fi, Bluetooth, sound, screens, drivers, colors, mouse cursor, shortcuts, and a Check-up that repairs common problems. |
| **Store** (`Super+Shift+U`) | Find, install and remove apps from your distribution, Flathub and, on Arch, the AUR in one place, by name or by what they are for. One app is one result, and you choose where it comes from. Shows pictures, sizes and what a Flatpak app may use, names what to use instead of Photoshop or Office, and tells you what leaves with an app before you remove it. |
| **Updates** (`Super+U`) | Updates of your distribution, Flatpak, programs you build from Git, and firmware, without a terminal, and new versions of the shell. On Arch also the AUR, and the news to read first. |
| **Monitor** (`Ctrl+Shift+Esc`) | Every processor core, memory, graphics card, disk, network and sensor. Shows which app uses them and can stop it. |
| **Disks** | Create, format, merge and grow partitions, and see how healthy a disk is. Mount partitions, also those of Windows on the same computer: once, or at every start. Changes wait in a plan and only run after you confirm. Clean up empties caches and removes old packages and crash reports with one button. |
| **Fonts** (`Super+Shift+F`) | See, install and remove fonts, and choose the ones for the desktop and the terminal. |
| **Game** (`Super+Shift+G`) | Your games in one place: Steam, Lutris, Epic, GOG and Amazon through Heroic, Windows programs you add, and your own PlayStation discs through emulators. Installs Proton (GE, DW, CachyOS), turns on GameMode and MangoHud per game, and sets up Vulkan with one button. |
| **Emulator** (`Super+G`) | Windows or Linux in a window with QEMU, from an ISO file you bring, and Android with the Play Store and adb, which it downloads from Google. Android games play with keyboard, mouse or gamepad: six layouts are ready, and you move the buttons on the screen. Keeps states to go back to, shares a folder, sets up virt-manager, and can hand a second graphics card to the machine. |
| **Runner** | Double-click a Windows program (`.exe`, `.msi`), an Android app (`.apk`) or a macOS app (`.dmg`) to open it. Uses Wine, Proton, an Android phone in Ararya Emulator, and Darling. Each of them is off until you turn it on, and you see what it downloads first. DXVK and VKD3D-Proton are set up with Wine, missing parts such as Visual C++ are found and fetched with one button, and what you install shows up in the app menu. |
| **Assistant** (`Super+/`) | Describe what does not work. The AI you choose (Claude Code, OpenCode, Codex, Gemini CLI, or a Gemini API key) reads the logs, finds the cause and offers repairs as buttons. Nothing runs until you press one. Conversations can be searched, pinned, renamed, saved and cleared, and `/` lists commands. |
| **Dev** (`Super+C`) | A local web server for Laravel, PHP and other projects: every folder in `~/Sites` gets its own address such as `blog.localhost`. New sites with Laravel starter kits, WordPress and more, PHP versions, HTTPS, databases, caught mail, queues and sharing. Also dev servers and their ports, recent projects, and a clean-up for `node_modules`, Rust and Flutter builds, and package caches. |
| **Backup** | Your home folder, encrypted, on an external disk every day. Uses restic. |
| **Restore** | On btrfs, a snapshot of the system before every update that you can go back to. |
| **Phone** | Files, clipboard and notifications between phone and computer, also those of calls and messages. Uses KDE Connect and is off until you turn it on. |
| **Arcade** (`Super+O`) | Focus rounds, stages that put a set of apps back on their workspaces, and a high score with badges. |

![Ararya Store with popular apps](docs/store.jpg)

| Hub | Assistant |
| :---: | :---: |
| ![Hub](docs/hub.jpg) | ![Assistant](docs/assistant.jpg) |
| **Updates** | **Dev** |
| ![Updates](docs/updates.jpg) | ![Dev](docs/dev.jpg) |
| **Game** | **Disks** |
| ![Game](docs/game.jpg) | ![Disks](docs/disks.jpg) |
| **Fonts** | **Files (Dolphin)** |
| ![Fonts](docs/fonts.jpg) | ![Dolphin](docs/files.jpg) |

<details>
<summary><b>Quick tools in the Hub</b></summary>

| Tool | What it does |
| --- | --- |
| **Wallpaper**, **More wallpapers** | Choose one of yours, or download from Wallpaper-Bank |
| **Screenshot**, **Record** | A picture of an area, or a video of the screen |
| **Text from screen**, **Pick a color** | Copy the words in a picture, or the color under the pointer |
| **Clipboard**, **Emoji** | What you copied before, and every emoji |
| **Night light** | Warmer colors, on or off |
| **Shortcuts**, **Screens** | All keys with search, and how your screens are arranged |

</details>

<details>
<summary><b>Your other apps in the same style</b></summary>

Dolphin has its own folders and line icons, Firefox comes without ads and widgets, VLC has a wavy progress bar, the terminal has a Starship prompt, Neovim is set up for web development with completion, tests and a debugger, and btop and htop follow the colors.

| Firefox | Neovim |
| :---: | :---: |
| ![Firefox](docs/firefox.jpg) | ![Neovim](docs/nvim.jpg) |
| **VLC** | **btop and htop** |
| ![VLC](docs/vlc.jpg) | ![btop and htop](docs/monitors.jpg) |

</details>

## Installation

Three steps. Everything you need is downloaded for you, also on a computer that only shows a black screen with text.

### 1. Find your system and run its line

| Your system | Run this first |
| --- | --- |
| **Arch**, EndeavourOS, CachyOS, Manjaro | Nothing, go to step 2 |
| **NixOS** | Nothing, go to step 2 |
| **Debian**, **Ubuntu**, Linux Mint, Pop!_OS, Zorin, Kali | `sudo apt install -y curl` |
| **Fedora**, Nobara, Rocky Linux, AlmaLinux, RHEL | `sudo dnf install -y curl` |
| **openSUSE** Tumbleweed | `sudo zypper install curl` |
| **Void** | `sudo xbps-install -Syu curl bash xz` |
| **Alpine** | `sudo apk add bash curl`, then type `bash` |
| **Gentoo** | `sudo emerge --noreplace net-misc/curl` |
| **Solus** | `sudo eopkg install curl` |
| Slackware, Guix System, Linux From Scratch | See [notes for your system](#notes-for-your-system) |

### 2. Install

Copy this line into a terminal and press `Enter`. Use your normal user, not root.

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Araryarch67/Ararya-Shell/main/install.sh)
```

It asks for your password and a few questions, such as which colors you like. If you are not sure, press `Enter`.

### 3. Restart and log in

Restart the computer. On the login screen choose **Hyprland** or **Ararya Shell**, and log in. Rara, the little ghost, shows you around.

No login screen, only text? Log in there and type `start-hyprland`. If that is not found, type `ararya-session`.

> [!TIP]
> Something went wrong? Run the line from step 2 again: it goes on where it stopped. Your old settings are safe in `~/.local/share/ararya/backup-<time>`.

![The installer](docs/installer.jpg)

### Does it work on my system?

| | System | How we know |
| --- | --- | --- |
| ✅ **Yes** | Arch and systems made from it | In daily use, and tested before every release |
| 🟢 **Yes, in a virtual machine** | Fedora 44+, Debian 14+, Ubuntu 27.04+, NixOS, openSUSE Tumbleweed, Rocky Linux, Void, Alpine, Gentoo, Guix System, Solus | A test installs it on a whole machine, logs in, opens Dolphin, VLC and Firefox, and takes pictures. Real computers have more parts that can surprise |
| 🟠 **Maybe** | RHEL, AlmaLinux, Slackware, Linux From Scratch, older Debian, Ubuntu and Fedora | Written for it, but not seen on it yet. In place of Linux From Scratch, a Debian without its package tool was tested |
| ❌ **No** | Fedora Silverblue, Bazzite, SteamOS, openSUSE MicroOS, Clear Linux | Their system can not be changed, or is no longer made |

Mint, Pop!_OS, Nobara and others work like the system they are made from. Not on Arch? Make a backup first, and [tell us](https://github.com/Araryarch67/Ararya-Shell/issues) how it went.

### Notes for your system

Open yours. If it is not here, there is nothing special to know.

<details>
<summary><b>Arch, brand new, with only the root user</b></summary>

Make a user of your own first. Write your name instead of `yourname`:

```bash
useradd -mG wheel yourname && passwd yourname
```

```bash
pacman -Syu --needed sudo && echo '%wheel ALL=(ALL:ALL) ALL' > /etc/sudoers.d/wheel
```

Type `exit`, log in as that user, and go to step 2.

</details>

<details>
<summary><b>NVIDIA graphics card</b></summary>

- **Arch:** after the installation run `~/.local/bin/ararya install drivers`.
- **Fedora:** install the driver from [RPM Fusion](https://rpmfusion.org/Howto/NVIDIA) first.
- **Debian, Ubuntu:** install the driver of your system first.
- **Systems that use Nix** (see below): only the free driver, nouveau, works. The one from NVIDIA is not set up there.

</details>

<details>
<summary><b>Debian: "user is not in the sudoers file"</b></summary>

Become root with `su -`, run this with your name, then log out and in again:

```bash
apt install -y sudo && /usr/sbin/usermod -aG sudo yourname
```

</details>

<details>
<summary><b>Fedora</b></summary>

Fedora does not have Hyprland. The installer asks if it may add [this source](https://copr.fedorainfracloud.org/coprs/lionheartp/Hyprland/) for it. A volunteer looks after it, not Fedora.

</details>

<details>
<summary><b>NixOS</b></summary>

The installer puts a folder in `/etc/nixos/ararya`, adds it to your `configuration.nix` and rebuilds the system. If that fails, your old file comes back. What you set yourself always counts more.

**With a flake**, it only copies the folder. Add it to your modules, rebuild, and run the installer again with `--no-packages`:

```nix
modules = [ ./configuration.nix ./ararya ];
```

</details>

<details>
<summary><b>Alpine: if <code>sudo</code> is missing</b></summary>

As root, with your user in the group `wheel` and the `community` repository turned on:

```bash
apk add bash curl sudo shadow && echo '%wheel ALL=(ALL:ALL) ALL' > /etc/sudoers.d/wheel
```

</details>

<details>
<summary><b>Gentoo</b></summary>

If Portage wants to change USE flags, accept them with `dispatch-conf` and run the installer again. The desktop itself is not compiled.

</details>

<details>
<summary><b>Slackware</b></summary>

You need Slackware-current, installed in full. Slackware 15.0 is too old for a virtual machine without 3D: windows stay empty there. On a real computer it is not tested. Then go to step 2.

</details>

<details>
<summary><b>Guix System</b></summary>

Add these to the services in your `config.scm`, run `sudo guix system reconfigure` with it, and go to step 2:

```scheme
(service nix-service-type)
(service bluetooth-service-type)
(simple-service 'ararya activation-service-type
  #~(system "[ ! -x /usr/local/lib/ararya/boot ] || /usr/local/lib/ararya/boot"))
```

They bring Nix and Bluetooth, and link the graphics drivers at every start. Without GDM, start the desktop from the console with `/usr/local/bin/ararya-session`.

</details>

<details>
<summary><b>Linux From Scratch</b></summary>

Build these from the BLFS book first: sudo, curl, tar, xz, Python 3, Linux-PAM, D-Bus, udev, elogind (or systemd), and a kernel with the driver of your graphics card.
NetworkManager, BlueZ, UPower and polkit are good to have. Then go to step 2: the installer tells you if something is missing.

</details>

<details>
<summary><b>What is Nix, and why does the installer use it?</b></summary>

Ararya Shell needs a new Hyprland (0.57) and Quickshell. Arch, Fedora, Debian 14 and Ubuntu 27.04 have them. Most others do not, so the installer gets them from [Nix](https://nixos.org), a collection of programs that works on every system.

- They live in their own folder, `/nix`, and do not mix with your other programs.
- The first download is about 3 GB, and you need about 10 GB of free space.

</details>

### For advanced users

Write these behind the line from step 2:

| Option | What it does |
| --- | --- |
| `--yes` | Asks nothing but your password |
| `--text` | Asks in the terminal instead of a window |
| `--theme NAME` | The colors. `--theme list` shows the names |
| `--no-apps` | Without Firefox and VLC |
| `--emulator` | Also installs QEMU for Ararya Emulator |
| `--plain-firefox` | Firefox keeps its own look |
| `--nvim`, `--no-nvim` | The Neovim setup instead of yours, or not at all |
| `--no-packages` | Only the settings in your home folder |
| `--help` | Everything else |

<details>
<summary><b>What the installer changes on your computer</b></summary>

- Files it replaces, including your Hyprland config, are kept in `~/.local/share/ararya/backup-<time>`.
- It turns on what a new system still lacks, such as a login screen, Bluetooth, network time, power modes, compressed memory and weekly SSD care, and installs processor fixes and missing fonts. You can switch this off.
- Your keyboard layout is taken over from the system. A login screen that is already there stays.
- Outside of Arch it adds the commands `pacman` and `checkupdates` to `/usr/local/bin` and `/usr/bin`. They pass on what the shell asks to the package tool of your system.
- At the end it runs the check-up and shows what is left.

</details>

### Updating

New versions show up in **Ararya Updates** (`Super + U`) with a button to install them, or run `ararya update`. Your settings stay.

Want to change Hyprland yourself? Write your settings and shortcuts in `~/.config/hypr/custom.lua`. Updates never touch that file.

<details>
<summary><b>If you changed other files</b></summary>

- A config file you changed, such as `hyprland.lua`, stays as it is. The new version is put next to it as `hyprland.lua.new`.
- Changes to the shell's own files in `~/.config/quickshell` are moved to the backup folder.

</details>

## Command line

| Command | What it does |
| --- | --- |
| `ararya update` | The newest version. `--all` updates the system too |
| `ararya install` | Repairs packages and files, keeps your settings. `ararya install virt-manager`, `emulator`, `drivers` or `games` adds those |
| `ararya backup` | Keeps your settings in one file |
| `ararya restore` | Deletes all settings and goes back to the defaults. Asks first and makes a backup; `ararya restore last` undoes it |
| `ararya dev` | Your sites. `ararya dev new blog` makes a Laravel app, `ararya dev help` lists the rest |
| `ararya doctor` | Looks for common problems. `ararya doctor fix` repairs them and asks before each one |

`ararya help` lists the rest.

## Shortcuts

| Keys | Action |
| --- | --- |
| `Super` | Launcher |
| `Super + Enter` / `E` / `B` | Terminal, files, browser |
| `Super + Tab` | All workspaces and their windows |
| `Alt + Tab` | Next window on this workspace |
| `Super + W` / `T` | Wallpapers, themes |
| `Super + P` | Displays |
| `Super + arrows` / `Super + Shift + arrows` | Go to the window next to it, change places with it |
| `Space` in the file manager | A look inside the file; arrows go to the next one |
| `Super + F` | Float a window, or put it back |
| `Super + A` | Full screen, and back |
| `Super + Shift + A` | Notification center |
| `Super + H` / `Super + Shift + F` / `Super + Shift + G` | Ararya Hub, Fonts, Game |
| `Super + .` | Emoji |
| `Super + V` | Clipboard history |
| `Super + Shift + S` / `D` | Screenshot of an area, or draw on it |
| `Super + Shift + T` / `C` | Copy text from the screen, pick a color |
| `Super + Shift + R` | Record the screen, and stop |
| `Super + N` | Night light |
| `Super + Z` | Quick settings, or hover the lower right |
| `Super + /` | Ararya Assistant |
| `Super + U` / `G` / `C` | Updates, Emulator, Dev |
| `Ctrl + Shift + Esc` | Monitor |
| `Super + L` | Lock |
| `Super + M` | Log out, restart, shut down |
| `Super + Shift + Esc` | Send all keys to the app, for virtual machines. The same keys end it |
| `Super + K` | All shortcuts, with search |

**Without a mouse:** `Tab` goes through the controls, the arrows go to the nearest one, and `Enter` or `Space` presses it. `Left` and `Right` move a slider,
`Ctrl + Tab` changes the page and `Esc` closes. Buttons that must be held are held with `Enter`.

**In the launcher:** type a sum (`15% of 240`) or convert units and money (`5 mi to km`, `100 usd to idr`). Start with `>` for commands, `:` for emoji or `/` for files only.

## Privacy and security

These features use the internet or an outside service:

| Feature | What is sent, and when |
| --- | --- |
| **Assistant** | Parts of logs and config files go to the service of the AI you picked when you ask something. Names, addresses, passwords and Wi-Fi names are replaced first, but no filter is perfect: click a step to see what was sent. The key is kept in your keyring, or in a file only you can read if there is none. |
| **AI chat in Firefox** | Off until you turn it on under Colors in Settings, with your own API key. The text of the open page, up to 60,000 characters, goes to Google Gemini with your question. The key and your chats are kept in your Firefox profile, not encrypted. |
| **Lyrics** | Off until you turn them on. LRCLIB, and Better Lyrics if it has nothing, get the title, artist, album and length of what plays while the Media tab is open. |
| **Exchange rates** | Come from the European Central Bank, and are asked for only when you type an amount of money. |
| **Runner** | Nothing until you turn a way on. Then packages come from Arch or the AUR, DXVK and Proton from GitHub, the Steam runtime from Valve, and Android from Google. The files you open stay on your computer. |
| **Firefox** | Asks Cloudflare for addresses (DNS), and falls back to your network's own. Turn its style off under Colors in Settings. |

With a free Gemini key, Google may use what you send to improve its products.

## Known limits

- **Other distributions than Arch** are new. The [table](#does-it-work-on-my-system) says how far each one is tested.
- **Disks** can not shrink partitions, and disks with an old MBR table can only be formatted. It refuses to erase partitions in use and saves the old partition table in `/var/backups/ararya-disks`. Still, back up what matters first.
- **Restore** needs btrfs with the system in its own subvolume. Your home folder is never changed, so it is not a backup of your files.
- **Emulator**: setting a graphics card aside counts from the next restart, and needs two cards and IOMMU. It was tested with an emulated card; laptops differ. Add `ararya_nogpu` to the kernel line at start-up to skip it once.
- **Runner**: not every Windows program works in Wine, and games with some kinds of anti-cheat do not start. macOS support is an experiment: Darling runs commands from macOS well, but most apps with windows do not open yet, and apps only for Apple chips can not run.
- **virt-manager** uses the same disks as Ararya Emulator. Run a machine in one place at a time.
- **Campus and office Wi-Fi** was tested with made-up networks only. Please [report](https://github.com/Araryarch67/Ararya-Shell/issues) if yours does not connect.
- **Colors**: open GTK 3 and most Qt apps change right away. Dolphin and Firefox have to be opened again.

## Help

1. Open Settings, then **Check-up**, or run `ararya doctor`.
2. Ask the **Assistant** (`Super + /`).
3. Still stuck? [Open an issue](https://github.com/Araryarch67/Ararya-Shell/issues) with your distribution, your version and what you did.

If a lock screen theme misbehaves, press `F12` for the built-in one. To take the tour again, search for "Welcome" in the launcher.

## Project structure

| Path | Contents |
| --- | --- |
| `config/quickshell` | The shell: `modules`, `services`, `components`, `scripts` |
| `config/hypr` | Hyprland config and scripts |
| `config/matugen` | Color templates, used by wallpaper colors and fixed themes |
| `config/ararya-lock` | Lock screen |
| `qtstyle` | The Qt style |
| `install.sh`, `tools/distro.sh` | The installer, and what it does on other distributions |
| `tools/nix` | The NixOS module, and the programs for distributions that lack them |
| `config/quickshell/scripts/compat` | Passes package questions on to dnf, apt, Nix and others |
| `packaging` | Files for an AUR package |
| `tests` | Tests, run for every change |

## Credits

- [caelestia-shell](https://github.com/caelestia-dots/shell) (GPL-3.0): layout, animation curves, timings and the panels at the edges
- [qylock](https://github.com/Darkkal44/qylock) by Darkkal44 (GPL-3.0): base of the lock screen
- [Material3-Boot](https://github.com/ScriptingCoral/Material3-Boot) by ScriptingCoral (Apache-2.0): icons of the boot menu
- [Ryoku](https://github.com/Ryoku-dev/ryoku) (GPL-3.0): ideas for the visualizer
- [Bibata](https://github.com/ful1e5/Bibata_Cursor) by Abdulkaiz Khatri (GPL-3.0): mouse cursor
- [Dolphin](https://apps.kde.org/dolphin/): `dolphinui.rc`
- [emojibase](https://emojibase.dev) (MIT): emoji names from Unicode CLDR
- Cinzel (SIL Open Font License): font of the lock screen
- [Starship](https://starship.rs) (ISC): the prompt of the terminal, based on its preset Jetpack
- [Wallpaper-Bank](https://github.com/JaKooLit/Wallpaper-Bank): wallpapers you can download, which belong to their makers

The wallpaper in the screenshots comes with Hyprland.

## License

Ararya Shell is free software under the [GPL-3.0](LICENSE).
