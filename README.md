<div align="center">

# Ararya Shell

**A complete, animated desktop shell for [Hyprland](https://hypr.land), built with [Quickshell](https://quickshell.org).**

[![Release](https://img.shields.io/github/v/release/Araryarch67/Ararya-Shell?style=flat-square&color=bac3ff&labelColor=121318)](https://github.com/Araryarch67/Ararya-Shell/releases/latest)
[![Fresh install](https://img.shields.io/github/actions/workflow/status/Araryarch67/Ararya-Shell/install.yml?branch=main&style=flat-square&label=fresh%20install&labelColor=121318)](https://github.com/Araryarch67/Ararya-Shell/actions/workflows/install.yml)
[![License](https://img.shields.io/github/license/Araryarch67/Ararya-Shell?style=flat-square&color=bac3ff&labelColor=121318)](LICENSE)

[Features](#features) · [Apps](#apps) · [Installation](#installation) · [Shortcuts](#shortcuts) · [Privacy](#privacy-and-security) · [Changelog](CHANGELOG.md)



https://github.com/user-attachments/assets/d70d96c6-5804-436a-a400-bb5a565accf0

</div>

## Overview

Ararya Shell turns Hyprland into a full desktop. It has a bar, a launcher, a dashboard and a lock screen, settings for the whole computer,
and fourteen apps for the things you would otherwise do in a terminal. Everything shares one look, which follows your wallpaper or a fixed theme, also in
Dolphin, Firefox, VLC, kitty, Neovim, btop, htop, and GTK and Qt apps.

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
| **Store** (`Super+Shift+U`) | Find, install and remove apps from Arch, Flathub and the AUR in one place, by name or by what they are for. One app is one result, and you choose where it comes from. Shows pictures, sizes and what a Flatpak app may use, names what to use instead of Photoshop or Office, and tells you what leaves with an app before you remove it. |
| **Updates** (`Super+U`) | Updates from Arch, the AUR, Flatpak, programs you build from Git, and firmware, without a terminal, new versions of the shell, and Arch news to read first. |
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

Dolphin has its own folders and line icons, Firefox comes without ads and widgets, VLC has a wavy progress bar, Neovim is set up for web development with completion, tests and a debugger, and btop and htop follow the colors.

| Firefox | Neovim |
| :---: | :---: |
| ![Firefox](docs/firefox.jpg) | ![Neovim](docs/nvim.jpg) |
| **VLC** | **btop and htop** |
| ![VLC](docs/vlc.jpg) | ![btop and htop](docs/monitors.jpg) |

</details>

## Installation

### Requirements

- Arch Linux or a distribution based on it
- Hyprland 0.57 or newer (the config is written in Lua)

### Install

```bash
git clone https://github.com/Araryarch67/Ararya-Shell
cd Ararya-Shell
./install.sh
```

A window asks which extra apps, colors and wallpapers you want. pacman asks for your password in the terminal first.

| Option | What it does |
| --- | --- |
| `./install.sh --text` | Asks in the terminal instead of a window |
| `./install.sh --emulator` | Also installs QEMU for Ararya Emulator |

Log out afterwards and choose Hyprland.

![The installer](docs/installer.jpg)

### What the installer changes

- Files it replaces, including your Hyprland config, are kept in `~/.local/share/ararya/backup-<time>`.
- It turns on what a new Arch still lacks, such as Bluetooth, network time, power modes, compressed memory and weekly SSD care, and installs processor fixes and missing fonts. You can switch this off.
- Your keyboard layout is taken over from the system.
- At the end it runs the check-up and shows what is left.

### Updating

New versions show up in **Ararya Updates** with what changed and a button to install them, or run `ararya update`. Your settings are kept.
For your own Hyprland settings and shortcuts make `~/.config/hypr/custom.lua`: updates never touch it.
A config file you changed yourself, for example `hyprland.lua`, stays as it is, and the new version is put next to it as `hyprland.lua.new`.
Changes to the shell's own files in `~/.config/quickshell` are moved to the backup folder.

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
3. Still stuck? [Open an issue](https://github.com/Araryarch67/Ararya-Shell/issues) with your version and what you did.

If a lock screen theme misbehaves, press `F12` for the built-in one. To take the tour again, search for "Welcome" in the launcher.

## Project structure

| Path | Contents |
| --- | --- |
| `config/quickshell` | The shell: `modules`, `services`, `components`, `scripts` |
| `config/hypr` | Hyprland config and scripts |
| `config/matugen` | Color templates, used by wallpaper colors and fixed themes |
| `config/ararya-lock` | Lock screen |
| `qtstyle` | The Qt style |
| `packaging` | Files for an AUR package |

## Credits

- [caelestia-shell](https://github.com/caelestia-dots/shell) (GPL-3.0): layout, animation curves, timings and the panels at the edges
- [qylock](https://github.com/Darkkal44/qylock) by Darkkal44 (GPL-3.0): base of the lock screen
- [Material3-Boot](https://github.com/ScriptingCoral/Material3-Boot) by ScriptingCoral (Apache-2.0): icons of the boot menu
- [Ryoku](https://github.com/Ryoku-dev/ryoku) (GPL-3.0): ideas for the visualizer
- [Bibata](https://github.com/ful1e5/Bibata_Cursor) by Abdulkaiz Khatri (GPL-3.0): mouse cursor
- [Dolphin](https://apps.kde.org/dolphin/): `dolphinui.rc`
- [emojibase](https://emojibase.dev) (MIT): emoji names from Unicode CLDR
- Cinzel (SIL Open Font License): font of the lock screen
- [Wallpaper-Bank](https://github.com/JaKooLit/Wallpaper-Bank): wallpapers you can download, which belong to their makers

The wallpaper in the screenshots comes with Hyprland.

## License

Ararya Shell is free software under the [GPL-3.0](LICENSE).
