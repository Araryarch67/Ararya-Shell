# Ararya Shell

**An arcade after closing time.** An animated desktop shell for [Hyprland](https://hypr.land), built with [Quickshell](https://quickshell.org).

![Welcome](docs/welcome.jpg)

> The last visitor has left. The machines are still on, and the lights hum a little.
> Rara, a small ghost, looks after the place at night. From tonight on it is yours.

That is the story behind the desktop, and you meet it everywhere. Pac-Man eats his way to your next workspace. Rara shows you around on
the first evening, saves the game before every update, watches the power room when something eats your processor, and sleeps on the lock
screen until you are back. Colors are the lights of the arcade: they follow your wallpaper or one of 15 fixed themes, in the shell and in your apps.

![Desktop](docs/desktop.jpg)

| Workspace overview | Dashboard |
| --- | --- |
| ![Overview](docs/overview.jpg) | ![Dashboard](docs/dashboard.jpg) |
| **Themes** | **Ararya Disks** |
| ![Themes](docs/themes.jpg) | ![Disks](docs/disks.jpg) |
| **Ararya Emulator** | |
| ![Emulator](docs/emulator.jpg) | |

## What is in it

- **Shell**: bar with Pac-Man workspaces, launcher, dashboard, notifications, sound with equalizer, network, Bluetooth, session menu, audio visualizer, night light.
- **Screen sharing**: when an app wants to see your screen, you pick from live pictures of screens, windows and workspaces, or draw an area.
- **Notification center** (`Super+A`): what you missed, by app, with buttons and replies that still work, and a do not disturb that ends by itself.
- **Clipboard history**: text, links, colors and images, with search and pins. Copies marked as secret by a password manager are not kept.
- **Screen tools**: screenshots, drawing and hiding things on them, copying text out of a picture, a color picker and a screen recorder.
- **Ararya Shell Settings**: fonts, colors, displays, shortcuts, default apps, lock screen themes, packages for games, and Hyprland's own options, without editing files.
- **Themes**: wallpaper colors through matugen, or Catppuccin (Mocha, Macchiato, Frappé, Latte), Everblush, Everforest, Gruvbox, Tokyo Night, Nord, Rosé Pine, Dracula, Kanagawa and One Dark. They also apply to Hyprland, kitty, Vim, GTK and Qt apps.
- **Ararya Disks**: see, create, format, merge and grow partitions. Changes are collected in a plan and only run after you confirm.
- **Ararya Updates and Restore**: waiting updates, new versions of the shell itself, Arch news, and on btrfs a snapshot before every update that you can go back to.
- **Ararya Monitor**: which apps use the processor, memory and graphics card, and a way to stop them.
- **Ararya Dev**: dev servers and their ports, recent projects to open in Neovim, and a clean-up for `node_modules`, Rust and Flutter builds, and package caches.
- **Ararya Arcade** (`Super+O`): focus rounds that keep notifications waiting outside, stages that put a set of apps back on their workspaces, and a high score with badges.
- **Ararya Backup**: your home folder, encrypted, on an external disk every day, and a way to get single files back. Uses restic.
- **Ararya Phone**: files, clipboard and notifications between phone and computer. Uses KDE Connect and is off until you turn it on.
- **Ararya Emulator**: Windows or Linux in QEMU, from an ISO file you bring. It can hand a second graphics card to the machine.
- **Password dialog** (polkit) and a **lock screen** in the same style. More than 40 lock screen themes from [qylock](https://github.com/Darkkal44/qylock) can be downloaded in Settings.
- **Qt style** that gives Dolphin and other Qt apps Material 3 shapes.

## Install

For Arch Linux and distributions based on it, with Hyprland 0.57 or newer (the config is written in Lua).

```bash
git clone https://github.com/Araryarch67/Ararya-Shell
cd Ararya-Shell
./install.sh
```

Use `./install.sh --emulator` to get QEMU for Ararya Emulator as well. pacman shows what it will install and asks first. Files that are replaced, including your Hyprland config, are kept in
`~/.local/share/ararya/backup-<time>`. Log out and choose Hyprland afterwards.

New versions show up in Ararya Updates, with what changed and a button to install them. Your settings are kept. If you changed a config file
yourself, for example `hyprland.lua`, it stays as it is and the new version is put next to it as `hyprland.lua.new`. Changes to the shell's own
files in `~/.config/quickshell` are moved to the backup folder. The history is in [CHANGELOG.md](CHANGELOG.md).

## Shortcuts

| Keys | |
| --- | --- |
| `Super` | Launcher |
| `Super + Enter` / `E` / `B` | Terminal, files, browser |
| `Super + Tab` | All workspaces and their windows |
| `Alt + Tab` | Next window on this workspace |
| `Super + W` | Wallpapers |
| `Super + P` | Displays |
| `Super + F` | Float a window, or put it back |
| `Super + A` | Notification center |
| `Super + .` | Emoji |
| `Super + V` | Clipboard history |
| `Super + Shift + S` / `D` | Screenshot of an area, or draw on it |
| `Super + Shift + T` / `C` | Copy text from the screen, pick a color |
| `Super + Shift + R` | Record the screen, and stop |
| `Super + N` | Night light |
| `Super + U` / `G` / `C` | Updates, Emulator, Dev |
| `Ctrl + Shift + Esc` | Monitor |
| `Super + L` | Lock |
| `Super + K` | All shortcuts |

Every window also works without a mouse: `Tab` goes through the controls, the arrows go to the nearest one, `Enter` or `Space` presses it,
`Left` and `Right` move a slider, `Ctrl + Tab` changes the page and `Esc` closes. Buttons that must be held are held with `Enter`.

If animations bother you, turn on **Reduce motion** in Settings, under Appearance. Things then fade instead of moving.

The launcher also finds files, works out sums (`15% of 240`), and converts units and money (`5 mi to km`, `100 usd to idr`).
Start with `>` for commands, `:` for emoji or `/` for only files. Exchange rates come from the European Central Bank, and are asked for only when you type an amount of money.

Search for "Ararya" in the launcher to find the apps, or for "Welcome" to take the tour again.

## Good to know

- Open GTK 3 and most Qt apps change color right away. Dolphin has to be opened again.
- Ararya Disks can not shrink partitions, and disks with an old MBR table can only be formatted. It refuses to erase partitions in use, and
  saves the old partition table in `/var/backups/ararya-disks`. Still, back up what matters first.
- Ararya Restore needs btrfs with the system in its own subvolume. Your home folder is never changed, so it is not a backup of your files.
- Setting a graphics card aside for Ararya Emulator counts from the next restart and needs a computer with two cards and IOMMU. It was
  tested with an emulated card; laptops differ. Add `ararya_nogpu` to the kernel line at start-up to skip it once.
- If a lock screen theme misbehaves, press `F12` for the built-in one.

## Where things are

| | |
| --- | --- |
| `config/quickshell` | The shell: `modules`, `services`, `components`, `scripts` |
| `config/hypr` | Hyprland config and scripts |
| `config/matugen` | Color templates, used by wallpaper colors and fixed themes |
| `config/ararya-lock` | Lock screen |
| `qtstyle` | The Qt style |
| `packaging` | Files for an AUR package |

## Credits and license

[GPL-3.0](LICENSE). The layout, animation curves and timings come from [caelestia-shell](https://github.com/caelestia-dots/shell) (GPL-3.0).
The lock screen is based on a theme from [qylock](https://github.com/Darkkal44/qylock) by Darkkal44 (GPL-3.0). `dolphinui.rc` comes from
[Dolphin](https://apps.kde.org/dolphin/). Emoji names come from Unicode CLDR through [emojibase](https://emojibase.dev) (MIT). The Cinzel font is under the SIL Open Font License. The wallpaper in the screenshots comes with Hyprland.
