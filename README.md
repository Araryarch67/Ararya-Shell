<div align="center">

# Ararya Shell

**A complete, animated desktop shell for [Hyprland](https://hypr.land), built with [Quickshell](https://quickshell.org).**

[![Release](https://img.shields.io/github/v/release/Araryarch67/Ararya-Shell?style=flat-square&color=bac3ff&labelColor=121318)](https://github.com/Araryarch67/Ararya-Shell/releases/latest)
[![Fresh install](https://img.shields.io/github/actions/workflow/status/Araryarch67/Ararya-Shell/install.yml?branch=main&style=flat-square&label=fresh%20install&labelColor=121318)](https://github.com/Araryarch67/Ararya-Shell/actions/workflows/install.yml)
[![License](https://img.shields.io/github/license/Araryarch67/Ararya-Shell?style=flat-square&color=bac3ff&labelColor=121318)](LICENSE)

[Install](#install) · [Does it work on my system?](#does-it-work-on-my-system) · [First steps](#first-steps) · [Apps](#apps) · [Help](#help)

https://github.com/user-attachments/assets/d70d96c6-5804-436a-a400-bb5a565accf0

</div>

Ararya Shell gives Linux a complete desktop: a bar, an app launcher, settings with buttons instead of text files, and fifteen apps of its own.
Everything takes its colors from your wallpaper. You do not need to know Hyprland to use it.

![The desktop with a terminal and the file manager](docs/desktop.jpg)

## Install

**1.** Open a terminal, paste this line and press `Enter`. Use your normal user, not root.

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Araryarch67/Ararya-Shell/main/install.sh)
```

**2.** Answer the questions. Not sure? Just press `Enter`.

**3.** Restart. On the login screen choose **Hyprland** or **Ararya Shell**, and log in.

That is all. The old settings that it replaces are kept in `~/.local/share/ararya/backup-<time>`.

| If this happens | Do this |
| --- | --- |
| `curl: command not found` | [Install curl](docs/install.md#get-curl) first |
| It stops halfway | Run the same line again. It goes on where it stopped |
| Only text after the restart, no login screen | Log in there and type `start-hyprland`, or `ararya-session` if that is not found |

You use **Slackware, Guix System, Linux From Scratch, Alpine**, a **NixOS flake** or an **NVIDIA card**? Read the [notes for your system](docs/install.md#notes-for-your-system) first. They are short.

## Does it work on my system?

| | System |
| --- | --- |
| ✅ **Yes** | Arch, EndeavourOS, CachyOS, Manjaro |
| 🟢 **Yes, tested in virtual machines** | Fedora 44+, Debian 14+, Ubuntu 27.04+, NixOS, openSUSE Tumbleweed, Rocky Linux, Void, Alpine, Gentoo, Guix System, Solus, Slackware 15.0+ |
| 🟠 **Probably** | Linux Mint, Pop!_OS, Nobara, AlmaLinux, RHEL, Linux From Scratch, and older versions of the ones above |
| ❌ **No** | Fedora Silverblue, Bazzite, SteamOS, openSUSE MicroOS, Clear Linux |

Not on Arch? Make a backup of your files first, and [tell us](https://github.com/Araryarch67/Ararya-Shell/issues) if something does not work.

## First steps

| Press | To |
| --- | --- |
| `Super` | Find an app, a file, or do a sum |
| `Super + H` | See every app and setting in one place |
| `Super + W` / `Super + T` | Change the wallpaper / the colors |
| `Super + Enter` / `E` / `B` | Open the terminal / your files / the browser |
| `Super + Tab` | See all windows |
| `Super + M` | Log out, restart or shut down |
| `Super + K` | See all other shortcuts |

`Super` is the key with the Windows logo.

New versions show up in **Ararya Updates** (`Super + U`), with a button to install them.

## Apps

| App | What it is for |
| --- | --- |
| **Settings** | Wi-Fi, Bluetooth, sound, screens, printers, colors. Its Check-up finds and repairs problems |
| **Store** | Get and remove apps |
| **Updates** | Update everything with one button |
| **Restore** | Go back when an update broke something (Arch) |
| **Backup** | A copy of your files on another disk, every day |
| **Disks** | Format disks, change partitions, clean up |
| **Monitor** | What makes the computer slow, and stop it |
| **Game** | All your games in one place |
| **Runner** | Open Windows programs and Android apps with a double click |
| **Emulator** | Windows, Linux or Android in a window |
| **Dev** | Websites on your own computer, with PHP and databases |
| **Assistant** | Ask an AI what is wrong, and repair it with a button |
| **Phone** | Files and notifications between phone and computer |
| **Fonts** | Get fonts and choose them |
| **Arcade** | Focus rounds and high scores |

| Dashboard | Launcher |
| :---: | :---: |
| ![Dashboard](docs/dashboard.jpg) | ![Launcher](docs/launcher.jpg) |
| **Store** | **Hub** |
| ![Store](docs/store.jpg) | ![Hub](docs/hub.jpg) |

![One click changes the colors everywhere](docs/themes.jpg)

## Help

1. Open **Settings, Check-up**, or run `ararya doctor` in a terminal.
2. Still stuck? [Open an issue](https://github.com/Araryarch67/Ararya-Shell/issues). Say which system you use and what you did.

## Read more

- [Installation in detail](docs/install.md): notes for each system, options, what is changed on your computer
- [Manual](docs/manual.md): every feature, app, shortcut and command, privacy, and known limits
- [Changes](CHANGELOG.md) in each version
- [For developers](docs/developing.md)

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
