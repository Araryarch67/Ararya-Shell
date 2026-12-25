# Ararya Shell

**An arcade after closing time.** An animated desktop shell for [Hyprland](https://hypr.land), built with [Quickshell](https://quickshell.org).

![Welcome](docs/welcome.jpg)

> The last visitor has left. The machines are still on, and the lights hum a little.
> Rara, a small ghost, looks after the place at night. From tonight on it is yours.

That is the story behind the desktop, and you meet it everywhere. Pac-Man eats his way to your next workspace. Rara shows you around on
the first evening, saves the game before every update, watches the power room when something eats your processor, and sleeps on the lock
screen until you are back. Colors are the lights of the arcade: they follow your wallpaper or one of 15 fixed themes, in the shell and in your apps.

![Desktop](docs/desktop.jpg)

| Every workspace at a glance | Ararya Hub, all apps in one place |
| --- | --- |
| ![Overview](docs/overview.jpg) | ![Hub](docs/hub.jpg) |
| **Dashboard** | **Launcher** |
| ![Dashboard](docs/dashboard.jpg) | ![Launcher](docs/launcher.jpg) |
| **Screens you arrange by dragging** | **Check-up: finds problems and repairs them** |
| ![Displays](docs/displays.jpg) | ![Check-up](docs/checkup.jpg) |
| **Ararya Fonts** | **Ararya Disks** |
| ![Fonts](docs/fonts.jpg) | ![Disks](docs/disks.jpg) |
| **Neovim** | **Firefox** |
| ![Neovim](docs/nvim.jpg) | ![Firefox](docs/firefox.jpg) |
| **VLC** | **Lock screen** |
| ![VLC](docs/vlc.jpg) | ![Lock screen](docs/lock.jpg) |

One click changes the colors of the shell and your apps together:

![Themes](docs/themes.jpg)

## What is in it

**The shell**

- **Bar, launcher, dashboard**: the bar on any side of the screen, Pac-Man workspaces, apps, sums, commands and (after a `/`) files from one field, media, how busy the computer is, session menu and an audio visualizer.
- **Screen edges and touchpad**: hover the right side for sound and light, pull it for the power buttons, pull again for the notifications, or scroll there for the volume. Swipe up with 3 fingers for all workspaces and with 4 for the launcher.
- **Notification center** (`Super+Shift+A`, or pull the power buttons): a sidebar as high as the screen with what you missed, by app, with buttons and replies that still work, and a do not disturb that ends by itself.
- **Screen tools**: screenshots, drawing and hiding things on them, copying text out of a picture, a color picker, a screen recorder, and a clipboard history that skips what a password manager marks as secret.
- **Screen sharing**: when an app wants to see your screen, you pick from live pictures of screens, windows and workspaces, or draw an area.
- **Dialogs of the system**: passwords, opening and saving files, choosing an app and error messages all have the same style, and so does the lock screen.

**Settings without editing files**

- **Check-up** looks for what people on Hyprland and Arch run into most: screen sharing, sleep, NVIDIA, sound, Bluetooth, clashing programs, missing letters, a full disk. Most findings come with a button that repairs them.
- **Quick settings** (`Super+Z`, or hover the lower right): Wi-Fi, Bluetooth, keep awake, night light, power mode, sliders.
- **Window panel**: click the title in the bar for everything about that window: floating, tab groups, opacity, workspaces, and rules that stay.
- **Media with lyrics** in the dashboard, line by line with the song.
- **Displays** (`Super+P`): drag the screens to match your desk, with resolution, refresh rate, scale, HDR and more. Changes undo themselves unless you confirm.
- **Wi-Fi and internet**: also for campus and office networks (WPA Enterprise with PEAP, TTLS or TLS, and eduroam), hotspot, VPN and DNS.
- **Drivers**: which graphics drivers are missing, whether games and video use the right card, and setup for CUDA and Intel NPUs.
- **Hyprland**: all of its options, shortcuts, window rules and animations.
- **Moving wallpapers**: videos and GIFs from Pictures/Wallpapers, which stand still behind a full screen, while locked and on battery.
- **Themes**: colors from your wallpaper through matugen, or Catppuccin (Mocha, Macchiato, Frappé, Latte), Everblush, Everforest, Gruvbox, Tokyo Night, Nord, Rosé Pine, Dracula, Kanagawa and One Dark.

**Your other apps in the same style**: Dolphin with its own folder and line icons, Firefox without ads and widgets, VLC with a wavy progress bar, kitty, Neovim set up for web development, Vim, and GTK and Qt apps in general.

## Ararya Hub

Press `Super+H` for every Ararya app, the quick tools and all settings in one window. Type to search, `Enter` opens the first result.

| App | What it does |
| --- | --- |
| **Settings** | Everything about the computer and the shell without editing files: Wi-Fi, Bluetooth, sound, screens, drivers, colors, mouse cursor, shortcuts, and a Check-up that repairs common problems. |
| **Updates** (`Super+U`) | Updates from Arch, the AUR, Flatpak, programs you build from Git, and firmware, without a terminal, new versions of the shell, and Arch news to read first. |
| **Monitor** (`Ctrl+Shift+Esc`) | Every processor core, memory, graphics card, disk, network and sensor. Shows which app uses them and can stop it. |
| **Disks** | Create, format, merge and grow partitions, and see how healthy a disk is. Changes wait in a plan and only run after you confirm. Clean up empties caches and removes old packages and crash reports with one button. |
| **Fonts** (`Super+Shift+F`) | See, install and remove fonts, and choose the ones for the desktop and the terminal. |
| **Game** (`Super+Shift+G`) | Your games in one place: Steam, Lutris, Epic, GOG and Amazon through Heroic, Windows programs you add, and your own PlayStation discs through emulators. Installs Proton (GE, DW, CachyOS), turns on GameMode and MangoHud per game, and sets up Vulkan with one button. |
| **Emulator** (`Super+G`) | Windows or Linux in a window with QEMU, from an ISO file you bring, and Android with the Play Store and adb, which it downloads from Google. Keeps states to go back to, shares a folder, sets up virt-manager, and can hand a second graphics card to the machine. |
| **Assistant** (`Super+/`) | Describe what does not work. Google Gemini, or the Claude Code, OpenCode, Codex or Gemini CLI you already have, reads the logs, finds the cause and offers repairs as buttons. Nothing runs until you press one. Conversations can be searched, pinned, renamed, saved and cleared, and `/` lists commands. |
| **Dev** (`Super+C`) | A local web server for Laravel, PHP and other projects: every folder in `~/Sites` gets its own address such as `blog.localhost`. New sites with Laravel starter kits, WordPress and more, PHP versions, HTTPS, databases, caught mail, queues and sharing. Also dev servers and their ports, recent projects, and a clean-up for `node_modules`, Rust and Flutter builds, and package caches. |
| **Backup** | Your home folder, encrypted, on an external disk every day. Uses restic. |
| **Restore** | On btrfs, a snapshot of the system before every update that you can go back to. |
| **Phone** | Files, clipboard and notifications between phone and computer, also those of calls and messages. Uses KDE Connect and is off until you turn it on. |
| **Arcade** (`Super+O`) | Focus rounds, stages that put a set of apps back on their workspaces, and a high score with badges. |

The quick tools below them:

| Tool | What it does |
| --- | --- |
| **Wallpaper**, **More wallpapers** | Choose one of yours, or download from Wallpaper-Bank |
| **Screenshot**, **Record** | A picture of an area, or a video of the screen |
| **Text from screen**, **Pick a color** | Copy the words in a picture, or the color under the pointer |
| **Clipboard**, **Emoji** | What you copied before, and every emoji |
| **Night light** | Warmer colors, on or off |
| **Shortcuts**, **Screens** | All keys with search, and how your screens are arranged |

## Install

For Arch Linux and distributions based on it, with Hyprland 0.57 or newer (the config is written in Lua).

```bash
git clone https://github.com/Araryarch67/Ararya-Shell
cd Ararya-Shell
./install.sh
```

![Installer](docs/installer.jpg)

A window asks what you want: extra apps, colors, and wallpapers from [Wallpaper-Bank](https://github.com/JaKooLit/Wallpaper-Bank) if you like. It also works from a console without a desktop. pacman asks for your password in the terminal first.
Prefer text? Use `./install.sh --text`, or `./install.sh --emulator` to get QEMU as well.

It also turns on what a new Arch still lacks, such as Bluetooth, the clock from the internet, power modes, compressed memory and weekly SSD care,
and installs the processor fixes and missing fonts. The window has a switch for it, the terminal asks first. At the end it runs the check-up and shows what is left.

Files that are replaced, including your Hyprland config, are kept in `~/.local/share/ararya/backup-<time>`. Log out and choose Hyprland afterwards.
Your keyboard layout is taken over from the system.

New versions show up in Ararya Updates, with what changed and a button to install them. Your settings are kept. If you changed a config file
yourself, for example `hyprland.lua`, it stays as it is and the new version is put next to it as `hyprland.lua.new`. Changes to the shell's own
files in `~/.config/quickshell` are moved to the backup folder. The history is in [CHANGELOG.md](CHANGELOG.md).

## In the terminal

| Command | |
| --- | --- |
| `ararya update` | The newest version. `--all` updates the system too |
| `ararya install` | Repairs packages and files, keeps your settings. `ararya install virt-manager`, `emulator`, `drivers` or `games` adds those |
| `ararya backup` | Keeps your settings in one file |
| `ararya restore` | Deletes all settings and goes back to the defaults. Asks first and makes a backup; `ararya restore last` undoes it |
| `ararya dev` | Your sites. `ararya dev new blog` makes a Laravel app, `ararya dev help` lists the rest |
| `ararya doctor` | Looks for common problems. `ararya doctor fix` repairs them and asks before each one |

`ararya help` lists the rest.

## Shortcuts

| Keys | |
| --- | --- |
| `Super` | Launcher |
| `Super + Enter` / `E` / `B` | Terminal, files, browser |
| `Super + Tab` | All workspaces and their windows |
| `Alt + Tab` | Next window on this workspace |
| `Super + W` / `T` | Wallpapers, themes |
| `Super + P` | Displays |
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

Every window also works without a mouse: `Tab` goes through the controls, the arrows go to the nearest one, `Enter` or `Space` presses it,
`Left` and `Right` move a slider, `Ctrl + Tab` changes the page and `Esc` closes. Buttons that must be held are held with `Enter`.

If animations bother you, turn on **Reduce motion** in Settings, under Appearance. Things then fade instead of moving.

The launcher also finds files, works out sums (`15% of 240`), and converts units and money (`5 mi to km`, `100 usd to idr`).
Start with `>` for commands, `:` for emoji or `/` for only files. Exchange rates come from the European Central Bank, and are asked for only when you type an amount of money.

Search for "Ararya" in the launcher to find the apps, or for "Welcome" to take the tour again.

## Good to know

- Something does not work? Open Settings, then **Check-up**, or ask the Assistant.
- Lyrics are off until you turn them on. Then LRCLIB, and Better Lyrics if LRCLIB has nothing, get the title, artist, album and length of what plays while the Media tab is open.
- Ararya Assistant sends parts of logs and config files to Google, or to the service of the coding agent you picked, when you ask something. Names, addresses, passwords and Wi-Fi names are replaced first, but no filter is perfect: click a step to see what was sent. With a free key Google may use it to improve its products. The key is kept in your keyring, or in a file only you can read if there is none.
- Machines shown in virt-manager use the same disk as in Ararya Emulator. Run them in one place at a time.
- Open GTK 3 and most Qt apps change color right away. Dolphin and Firefox have to be opened again.
- Gemini in Firefox's sidebar is off until you turn it on under Colors in Settings. It needs your own API key from Google. The text of the page you have open, up to 60,000 characters, goes to Google with your question. With a free key Google may use it to improve its products. The key and your chats are kept in your Firefox profile, not encrypted.
- Firefox asks Cloudflare for addresses (DNS), and falls back to your network's own. Turn its style off under Colors in Settings.
- Campus and office Wi-Fi was tested with made-up networks only. Please [tell](https://github.com/Araryarch67/Ararya-Shell/issues) if yours does not connect.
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
[Dolphin](https://apps.kde.org/dolphin/). Emoji names come from Unicode CLDR through [emojibase](https://emojibase.dev) (MIT). The Cinzel font is under the SIL Open Font License. The mouse cursor is [Bibata](https://github.com/ful1e5/Bibata_Cursor) by Abdulkaiz Khatri (GPL-3.0). The visualizer takes ideas from [Ryoku](https://github.com/Ryoku-dev/ryoku) (GPL-3.0). The panels at the edges follow [caelestia-shell](https://github.com/caelestia-dots/shell) (GPL-3.0). The wallpapers you can download come from [Wallpaper-Bank](https://github.com/JaKooLit/Wallpaper-Bank) and belong to their makers. The one in the screenshots comes with Hyprland.
