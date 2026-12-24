# Ararya Shell

A minimal, animated desktop shell for [Hyprland](https://hypr.land), built with [Quickshell](https://quickshell.org).
Every color follows your wallpaper or one of 15 fixed themes, in the shell and in your apps.

![Desktop](docs/desktop.jpg)

| Workspace overview | Dashboard |
| --- | --- |
| ![Overview](docs/overview.jpg) | ![Dashboard](docs/dashboard.jpg) |
| **Themes** | **Ararya Disks** |
| ![Themes](docs/themes.jpg) | ![Disks](docs/disks.jpg) |

## What is in it

- **Shell**: bar with Pac-Man workspaces, launcher, dashboard, notifications, sound with equalizer, network, Bluetooth, session menu, area screenshots, audio visualizer.
- **Ararya Shell Settings**: fonts, colors, displays, shortcuts, default apps, lock screen themes, packages for games, and Hyprland's own options, without editing files.
- **Themes**: wallpaper colors through matugen, or Catppuccin (Mocha, Macchiato, Frappé, Latte), Everblush, Everforest, Gruvbox, Tokyo Night, Nord, Rosé Pine, Dracula, Kanagawa and One Dark. They also apply to Hyprland, kitty, Vim, GTK and Qt apps.
- **Ararya Disks**: see, create, format, merge and grow partitions. Changes are collected in a plan and only run after you confirm.
- **Password dialog** (polkit) and a **lock screen** in the same style. More than 40 lock screen themes from [qylock](https://github.com/Darkkal44/qylock) can be downloaded in Settings.
- **Qt style** that gives Dolphin and other Qt apps Material 3 shapes.

## Install

For Arch Linux and distributions based on it, with Hyprland 0.57 or newer (the config is written in Lua).

```bash
git clone https://github.com/Araryarch67/Ararya-Shell
cd Ararya-Shell
./install.sh
```

pacman shows what it will install and asks first. Files that are replaced, including your Hyprland config, are kept in
`~/.local/share/ararya/backup-<time>`. Log out and choose Hyprland afterwards. To update, run `git pull` and `./install.sh` again;
your settings are kept.

## Shortcuts

| Keys | |
| --- | --- |
| `Super` | Launcher |
| `Super + Enter` / `E` / `B` | Terminal, files, browser |
| `Super + Tab` | All workspaces and their windows |
| `Alt + Tab` | Next window on this workspace |
| `Super + W` | Wallpapers |
| `Super + P` | Displays |
| `Super + Shift + S` | Screenshot of an area |
| `Super + L` | Lock |
| `Super + K` | All shortcuts |

Search for "Ararya" in the launcher to find Settings and Disks.

## Good to know

- Open GTK 3 and most Qt apps change color right away. Dolphin has to be opened again.
- Ararya Disks can not shrink partitions, and disks with an old MBR table can only be formatted. It refuses to erase partitions in use, and
  saves the old partition table in `/var/backups/ararya-disks`. Still, back up what matters first.
- If a lock screen theme misbehaves, press `F12` for the built-in one.

## Where things are

| | |
| --- | --- |
| `config/quickshell` | The shell: `modules`, `services`, `components`, `scripts` |
| `config/hypr` | Hyprland config and scripts |
| `config/matugen` | Color templates, used by wallpaper colors and fixed themes |
| `config/ararya-lock` | Lock screen |
| `qtstyle` | The Qt style |

## Credits and license

[GPL-3.0](LICENSE). The layout, animation curves and timings come from [caelestia-shell](https://github.com/caelestia-dots/shell) (GPL-3.0).
The lock screen is based on a theme from [qylock](https://github.com/Darkkal44/qylock) by Darkkal44 (GPL-3.0). `dolphinui.rc` comes from
[Dolphin](https://apps.kde.org/dolphin/). The Cinzel font is under the SIL Open Font License. The wallpaper in the screenshots comes with Hyprland.
