# Changes

## 1.19.0

### New
- **An app that is still open in its old version** after an update from GitHub: Ararya Shell tells you, and one button in Ararya Updates or its page in the store closes OpenKlip and opens the new one. Not while it is working on something.

## 1.18.0

### New
- **Updates for apps from GitHub**: Ararya Updates finds new versions of OpenKlip and Donat, and their page in Ararya Store has a button for it. It also shows the version you have, no longer the newest one.

## 1.17.0

### New
- **Force close**: Super+Shift+Q ends an app that hangs, also when Super+Q does nothing. When the driver of the graphics card holds the app, so that nothing can end it, it says so and puts the window out of the way.
- **OpenKlip in Ararya Store**: makes vertical clips from live streams, and posts them.

### Fixed
- Websites are still found after a VPN or a change of the DNS where another program holds the cable, as on Alpine and Slackware.
- Alpine finds its other servers again: its list of them only had addresses without encryption, and was taken for empty.
- A VPN that does not answer in time is switched off, so another password can be tried right away.
- Force quit in the panel of a window ends the whole app, also from Flatpak.
- Ararya Monitor keeps running when the driver of an NVIDIA card hangs.
- Networks can be added and changed where NetworkManager is older than the rest, as on Slackware 15.
- OpenVPN works right after its package came, also on Void, where NetworkManager did not notice it.

## 1.16.2

- **Every app passes on Ubuntu** now, which makes 13 of the 14 tested systems. A new test with a real OpenVPN server found what is still open: OpenVPN on Gentoo, Void and Slackware 15. WireGuard works on all of them.

### Fixed
- OpenVPN also works where another program holds the cable, as on Ubuntu for servers.
- Ararya Dev: MariaDB on Ubuntu.
- OpenVPN is found on Gentoo and others where parts of the shell come from Nix.

## 1.16.1

- **Every app passes on openSUSE and Guix System** now, which makes 12 of the 14 tested systems. Still open: MariaDB in Ararya Dev and OpenVPN on Ubuntu, and VPNs on Gentoo. On Guix System, printers, shared folders and OpenVPN have to come from your system configuration.

### Fixed
- Wi-Fi and internet was empty where another program holds the connection, as on Gentoo. It now says so, with a button that turns NetworkManager on.
- VPN on Ubuntu for servers and others that keep it away from NetworkManager: asks for your password once and lets it in.
- The fastest server on Ubuntu is also looked for in your country, not only where Ubuntu suggests.
- Ararya Dev: sites at port 80 on openSUSE, and the setup on Guix System.
- DNS works on systems without getent.
- OpenVPN has been tested with a real server, on Fedora. It says when the name or the password is wrong.

## 1.16.0

### New
- **Settings > Wi-Fi and internet > Downloads of the system**: finds the fastest server for packages. It measures real downloads from servers near you and compares them with yours. Only one that is clearly faster is offered, otherwise nothing changes. The servers from before stay in the list, and one click brings the old list back. For Arch and its relatives, Ubuntu, Alpine and Void; the others choose a server by themselves.
- **DNS for the whole computer**: Cloudflare, Quad9, Google, AdGuard, Mullvad or a server of your own, with the time each one takes. Encrypted where the system can do it (systemd-resolved). Some internet providers answer every plain DNS question themselves, so choosing a server had no effect there. Settings now finds that out and says so. When names are not found with the new server, everything goes back by itself.
- **Windows programs** take the colors and the font of the shell: menus, buttons and file dialogs of Roblox Studio (Vinegar), Ararya Runner and Wine. It follows your wallpaper, loads nothing into a program, and has a switch under Settings > Colors. Games in Ararya Game stay as they are.
- **VPN**: sign in to OpenVPN with your name and password, and get its package with a button.
- **Every app passes on more systems**: Debian and NixOS now too, after Alpine, Rocky Linux and Slackware 15 with the version before. Still open: MariaDB in Ararya Dev and some VPNs on Ubuntu, sites at port 80 on openSUSE, and Ararya Dev on Guix System. OpenVPN has not been tested with a real server yet.

### Fixed
- Nothing you changed in Wi-Fi and internet had an effect: switches, DNS, adding a VPN. The orders did not reach NetworkManager.
- A WireGuard file can have any name. A VPN only counts as connected once its server has answered, and one that does not answer is switched off again, so the internet keeps working.
- Ararya Dev: MariaDB starts on Debian, and Valkey is found on Debian and Ubuntu.
- Ararya Emulator: new machines start on Ubuntu.
- NixOS: programs can ask for your password again.
- Guix System: packages are found, and Disks and Backup work without findmnt.

## 1.15.0

### New
- **The apps on other distributions**: a test now installs the shell on whole machines with 14 systems, opens every window, and uses the apps: installs and removes a package, makes a partition, backs up a file and gives it back, runs a PHP site with a database. Fedora, Void, Solus, Slackware -current and Linux From Scratch pass it.
- **Known gaps elsewhere**, for the next versions: MariaDB in Ararya Dev on Debian and Ubuntu, new machines in Ararya Emulator on Ubuntu, sites at port 80 on openSUSE, and what asks for the password or installs packages on NixOS and Guix System.
- **Systems without systemd** (Void, Alpine, Slackware, Guix System, Gentoo with OpenRC): the shell brings a small stand-in, which only the shell sees. Restart and shut down, Backup, Disks, the equalizer, and the servers and timers of Ararya Dev need it.
- **Ararya Dev and Ararya Emulator**: what a distribution lacks comes from Nix, where the installer brought that.
- **Ararya Fonts** gets coding fonts with icons on every distribution, straight from Nerd Fonts where there are no packages of them.
- **Settings > Date and system > Mouse**: a click with the wheel no longer pastes the text you selected last. This goes for every app; Firefox and GTK apps also have their own setting for it, which follows. The switch turns it back on.
- The README is short. Details moved to `docs/install.md` and `docs/manual.md`.

### Fixed
- The command `ararya` starts on Alpine.
- Ararya Dev finds PHP, Apache, nginx, PostgreSQL and phpMyAdmin where other distributions put them, and gives its certificate to systems like Debian.
- Ararya Emulator finds the UEFI of other distributions, or uses the one of QEMU.
- Shared folders start on Debian and Ubuntu, where the service has another name.
- What only Arch has says so elsewhere, in place of a button that fails: snapshots, 32-bit packages, Darling, and keys for Secure Boot.

## 1.14.1

### New
- **The terminal**: a new window greets you with the ghost and facts about the computer (fastfetch), and has a Starship prompt in the colors of the theme. For Bash, Zsh and fish. A prompt or greeting of your own stays as it is.
- **The logo of your distribution** in the bar, the dashboard and the settings.
- **Dolphin and VLC look the same everywhere**: the style is now also built for VLC with Qt 5, and into the programs from Nix. Firefox as a snap gets its look too.

### Fixed
- On Fedora and others that start as text, the login screen now opens after the installation, and has its theme.
- The installer no longer asks for a password that sudo does not need.
- Systems without a login screen, such as Void, Alpine, Gentoo and Linux From Scratch: the desktop now starts from the console, with sound.
- Ubuntu: the login screen starts, and shows our theme instead of the one that comes with it. Debian and Ubuntu start with a wallpaper.
- Firefox and GTK apps are dark, with the right font, also when Ararya Shell was installed from a console.
- The check-up understands systems without systemd, and programs from Nix.
- Programs from Nix: when the connection breaks, the installation goes on where it stopped, up to four times. A full disk is called by its name.
- Programs from Nix: VLC opens its window, file dialogs and screen sharing work on Rocky Linux and openSUSE, and Firefox follows the colors.
- Programs from Nix: the lock screen accepts your password on every distribution. On openSUSE and Solus it could not check it.
- Guix System: the lock screen of the shell no longer crashes, which left you with the plain one.
- Programs from Nix: VLC is installed also where Firefox was there before, and Ararya Store can install its apps.
- Ubuntu: Firefox is installed, and has the colors of the shell although it is a snap.
- Gentoo and Guix System: windows keep their distance from the bar, and the clipboard history and the list of networks work.
- Alpine: the screen locks by itself, and other helpers of the shell run.
- Slackware: works, also 15.0 in a virtual machine without 3D.
- A system without `/dev/shm`, where every window would stay empty, is told so before the installation.
- Solus: the terminal finds the programs of the desktop, and so has its greeting and prompt.
- Guix System: the mouse cursor of the theme, and sound for every program.
- NixOS: Documents, Pictures and your other folders are there from the start.

## 1.14.0

### New
- **From an empty Arch to the desktop with one command**: `bash <(curl -fsSL https://raw.githubusercontent.com/Araryarch67/Ararya-Shell/main/install.sh)` gets the newest release by itself, also without git.
- **A login screen**: a computer that has none gets SDDM, with a night city in pixels. More themes are in Settings, Lock and login. Another login screen, or Hyprland started from the console, stays as it is.
- **The installer in the terminal** asks what the window asks. `--yes` asks nothing but your password, and `--theme`, `--no-apps`, `--plain-firefox`, `--nvim` and `--no-nvim` choose without questions.

- **Other distributions**: Fedora, Debian, Ubuntu, NixOS, openSUSE, Rocky Linux, Void, Alpine and Gentoo, where an automatic test installs the real packages and starts the programs, and Solus, Slackware, Guix System and Linux From Scratch, which are not tested yet. The installer uses their own packages where Hyprland is new enough, a module on NixOS, and Nix everywhere else. Store and Updates work with the package tool that is there.
- **The README** explains the installation in three steps, with notes for each system.

### Fixed
- A long download no longer asks for your password again, and an outdated package list no longer stops the installer.

## 1.13.1

### Fixed
- **Launch options show only your own**: what tells HoYoPlay which game to start, such as `--game=hk4e_global`, is kept apart and cannot be deleted by accident.

## 1.13.0

### New
- **GameMode for every game** you play from Ararya Game, whatever shop it comes from. It is on by itself, and you can switch it off for one game or for all. It is asked from outside: the settings of Steam stay as they are, and nothing is loaded into the game.
- **A frame limit that fits the screen**: games that run through Proton draw at most as many frames as your fastest screen can show. Choose another number or none under Performance, or for one game on its own page.

## 1.12.0

### New
- **Name and picture of every game** in Ararya Game, also of those from Steam and other shops: open a game and press a pencil. A picture can be a cover, an icon or the icon inside a Windows program, and one click brings back what the shop says.
- **What an installer installed** shows up by itself in Ararya Game, with its name and icon. Add puts it on the shelf in place of the installer. A launcher such as HoYoPlay becomes a shop, like Steam: it stands under Shops, and what you install in there comes to the shelf by itself, with the picture and logo from the launcher.
- **HoYoPlay from the Shops page**: Install fetches its installer from HoYoverse and opens it, and Update puts a new version in when there is one, after its checksum is right.
- **Anime games always run with the newest DW-Proton**, such as Genshin Impact, Honkai: Star Rail and Wuthering Waves. It is fetched when it is missing, a new one is offered with one click, and you can mark a game that Ararya does not know.
- **Choose the game**: point a game you added at another program at any time, and its saves stay.

### Fixed
- **No small white window** with only an icon beside HoYoPlay any more.
- **Long names** no longer run out of their card or out of the bubble of Rara.

## 1.11.1

### Better
- **One window for choosing files**: Ararya Game, Runner, Emulator, Assistant, Dev, Backup, Phone, Updates and the settings now ask with the same window as your apps, with places, recent files, search and pictures. Before, a plain gray one came up.

## 1.11.0

### New
- **Wallpaper styles move**: characters, Pac-Man, dots, bricks and all the others can twinkle, fall like rain or go in waves, at the speed you like. They stand still behind a full screen, while locked, on battery and with reduced motion. Choose it, or turn it off, under Wallpapers > Style.

### Fixed
- **Moving wallpapers** stand still behind a full screen also when the sound bars are off. Before, they could go on playing where nobody saw them.

## 1.10.0

### New
- **Wallpaper styles**: your wallpaper made of characters (ASCII art), Pac-Man and ghosts, dots, pixels, bricks, dither, lines or diamonds. Choose the size, and the colors of the picture, of the theme or a single one. It works for moving wallpapers and transitions as well. Under Wallpapers > Style.
- **A debugger in Neovim** for JavaScript, TypeScript, Dart, Rust and C, and for Python, PHP and Go after one install that it names. `F9` sets a stop, `F5` starts, the arrow keys step, and the values stand beside the code.
- **A new start page in Neovim** with Rara, your last files on the keys 1 to 5, and Pac-Man.

### Better
- **Completion in Neovim** also comes up while you type a command or a search, and the arrow keys choose in every list.
- **Neovim shows its keys**: press Space and wait. New are keys for tests, Git, switches, scripts of the project and running the open file.
- **Neovim's colors follow** a theme you chose while it was closed. Its status line is square.
- **Neovim's config is in small files**, one for each subject. Your own things go in `lua/custom/`, which updates leave alone.
- **Dolphin floats in the middle** of the screen.

## 1.9.1

### Better
- **The Hyprland config is in small files**: `hyprland.lua` only lists what is loaded, and `hypr/parts/` has a folder for each subject with one small file per thing, for example `look/blur.lua` or `binds/system/screenshot.lua`. Nothing changes in how it works. If you changed `hyprland.lua` yourself, yours stays and the new one is next to it as `hyprland.lua.new`.
- **Your own Hyprland settings** can go in `~/.config/hypr/custom.lua`. Updates leave it alone, and `ararya backup` keeps it.
- **A mistake in the Hyprland config names the right file and line**, also in shortcuts, window rules and variables. It stops only the file it is in, and a file that is gone is named while the rest still loads. A broken file of Settings is reported as well, before it was skipped without a word.
- **For who reads the code**: the four largest scripts (`web.py`, `game.py`, `assist.py`, `runner.py`) are now short doors to `scripts/parts/`, with one file for each subject.
- **AI is called AI**: windows no longer say Gemini where any AI can answer. The name is only there where you choose it, need its key, or should know who gets what you send. The chat for Firefox is now called Ararya AI: if you use it, press Update under Colors in Settings.

### Fixed
- **Dolphin's sidebar on a scaled screen** has line icons, as it was meant to. It showed small colored folders there.

## 1.9.0

### New
- **The login screen (SDDM) has its own theme** in Settings > Lock and login: all themes of qylock, separate from the lock screen or the same. The eye shows one in a window before you pick it. The rest of your SDDM settings stays as it is.
- **Secure Boot** in Settings: five steps with a button each. It makes keys of your own, signs the boot menu and the kernels, also after updates, and says what to do in the firmware.
- **Looks for the boot menu (rEFInd) and the start animation (Plymouth)**, with the logo, Rara and the colors of the shell. For now with a command: `python3 ~/.config/quickshell/scripts/boot.py` says how. What it changes is kept first, and `undo` brings it back. Icons by Material3-Boot.

## 1.8.0

Every app was gone through for mistakes, safety and things that were hard to understand.

### New
- **Ararya Disks** shows the health of a disk in words, ejects a whole drive, and explains what each partition is for.
- **Ararya Updates** says in plain words why something failed and has a button that repairs it. It warns before a large update with too little room or battery.
- **Ararya Store** has more than the first page of every shelf, and can remove a Flatpak app together with its saved data.
- **Ararya Dev** puts database backups back, brings in `.sql` files, and opens projects in the editor you choose. A public link closes after 12 hours.
- **Ararya Game** closes a game that hangs, says why one did not start, and lets you choose its name and picture. **Ararya Runner** closes all Windows programs at once.
- **Ararya Backup** searches by name, checks whether the backups are whole, leaves out folders, gets everything back at once, shows the password again and ejects the disk.
- **Ararya Phone** sends a link or a note, and shows the signal.
- **Ararya Monitor** says what a program is and where it comes from.
- **Quick Look** copies what it shows and opens its folder.
- **Settings**: a code that lets a phone join your Wi-Fi, a copy of all your settings to keep or take along, and undo after a reset. Check-up also looks at the firewall, logins from afar, old updates and missing backups.
- **Ararya Hub** finds things with several words, and offers the store, your apps or the assistant when nothing has that name. Lock and turn off are there too.
- **Ararya Arcade**: rounds of any length, and five minutes more while one runs.

### Safer
- Previews of downloads are made in a closed room, without the internet or your other files.
- Joining a Wi-Fi without a password asks first, and warns when a network you know has lost its password.
- A program that puts itself on the list of startup apps is announced at the next login.
- Shared sites, partitions mounted at every start, programs from Git, and what the assistant may send or run have stricter limits.
- Forgetting a phone, deleting a snapshot or a stage, and forcing a program to stop ask first. The shell itself can not be stopped by accident.

### Fixed
- The computer no longer goes to sleep in the middle of an update, a backup or a change to a disk.
- Damaged lists of games, programs and stages are kept aside instead of being written over.
- The hub showed the last backup with a date in 1970.
- Choosing a default app no longer breaks the shortcut of another one with quotes in its command.
- One database with an odd name no longer stops the backup of all others.

## 1.7.1

### Better
- **Displays for up to ten screens**: the drawings show every screen that is really there, laptop, upright or wide, with its number. Modes are remembered for each set of monitors, and texts say how many there are.

### Fixed
- A screen that was switched off by itself comes back when it is the only one left besides the laptop.
- With three screens or more, dragging one no longer moves others that already stand right.

## 1.7.0

### New
- **Ararya Store** (`Super+Shift+U`): find, install and remove apps from Arch, Flathub and the AUR without a terminal. Search by name or by what an app is for. An app is one result, wherever it comes from, with pictures, sizes and what it may use. Looking for Photoshop, Word or another Windows program shows what people use instead.
- Before an app is removed, the store lists what leaves with it. What the computer or the shell needs cannot be removed there.
- Riflay and Donat, by the maker of the shell, are in the store too, checked against the checksum of their release.
- Enter in the launcher looks in the store when nothing was found, and the assistant can find apps and install them after your yes.
- **USB drives, memory cards and discs** announce themselves with Open and Eject. An icon in the bar shows them as long as they are there, and Eject tells which program still uses a drive. Locked ones ask for their password. Settings > Date and system decides whether they ask, open by themselves or stay quiet.
- **Ararya Disks mounts partitions**: once, or at every start, also those of Windows on the same computer. It is tried before it is written to `/etc/fstab`, and the computer starts even when the partition is missing. A Windows that did not shut down completely is only opened for reading.
- **Quick Look**: `Space` in the file manager shows pictures, videos, music, PDFs, text, archives, folders and fonts. The arrows go to the next file. Selection mode of the file manager moved to `Shift+Space`.
- **Startup apps**, **Printers** and **Network folders** in Settings.
- `Super+Shift+arrows` swaps a window with its neighbour.

### Better
- The apps of Ararya Hub need less memory: icons come in three finenesses instead of one for every size, and the font list in Settings only loads the fonts when you open it.
- Ararya Monitor says how much memory is still available, and that the cache is given back when it is needed.

### Fixed
- Apps from Flathub show up in the launcher also when Flatpak was installed after the login.
- Apps that ask to start at login now do. Hyprland does not look for them by itself.
- A click on "Welcome to version" always opens what is new, also from the notification center and after a restart of the shell.

## 1.6.2

### Better
- **The shell needs much less memory, and less of the graphics card's**: the free space along the edges of the screen no longer takes four windows with a renderer each, buffers nothing used are gone, and the visualizer has a window only while there is sound. Log in again after the update.

## 1.6.1

### Better
- **The shell no longer grows over the hours**: the kernel rounded its memory up to blocks of 2 MB, which added over 100 MB in a day. Memory of closed windows is given back as well. Log in again after the update.
- **The visualizer rests while windows cover it**, instead of keeping the graphics card awake behind them.
- **Graphics in Ararya Monitor** names the card it measures. With two cards it showed the work of the built-in one under the name of the other. The slow clock of a resting card counts too, so light work no longer looks heavy.
- Ararya Monitor does not offer to stop Hyprland, since that closes everything.

## 1.6.0

### New
- **Ararya Runner opens programs from other systems with a double click**: Windows programs and installers (`.exe`, `.msi`), Android apps (`.apk`) and macOS apps (`.dmg`).
  - Everything is off at first. Windows programs, Windows games, Android and macOS are turned on one by one, in Runner or in the tour of the first start. You see what is downloaded, from where and how large it is, before you say yes.
  - Before a new file is opened you see its real name, maker, picture and where you downloaded it. A program you opened before starts at once.
  - What an installer brings gets into the app menu, and can be uninstalled from Runner.
  - DirectX 8 to 12 is drawn through Vulkan: DXVK and VKD3D-Proton are set up with Wine, together with the Vulkan driver of your graphics card. Proton has its own.
  - When a program lacks a part, such as Visual C++, Runner says which one and gets it. If it does not work with Wine, try Proton with one press, or ask the Assistant.
  - Letters and windows of Windows programs fit the scale of your screen.
  - macOS apps use Darling, which is young: most apps with windows do not open yet, and Runner says so.
- **Android 17** in Ararya Emulator, on a phone with the screen of a Pixel 10.
- **Android games with keyboard, mouse and gamepad**: press the gamepad on a running Android machine.
  - Layouts for shooters, MOBAs, open worlds, races, swiping and platformers are ready. Each game remembers its own.
  - F10 moves the buttons to where the game has them, F1 catches the mouse to look around, F12 leaves.
  - While the phone is upright, the keys type instead.
- **Pick the graphics card that draws Android**, on computers with a built-in one and an NVIDIA one.

## 1.5.4

### Better
- **Dashboard tabs change quickly.** The new page slides in a little within a quarter of a second, without passing the pages in between or bouncing.

## 1.5.3

### New
- **btop and htop in the colors of the shell.** They follow your wallpaper or theme, and btop changes while it is open.
- **Games have a thin border** in the color of your theme. In full screen there is still nothing around them.
- The README has a video of everything, new pictures and a clearer order.

## 1.5.2

### New
- **All workspaces** (`Super+Tab`) has a new look: the ones with windows are large, the empty ones wait in a row below, and the wallpaper is blurred behind them. Type to find a window and press Enter to go there. Point at a window to see its whole title and to close it, or close it with the middle button. The time and the music are at the top.
- **Ararya Dev is a local web server** for Laravel, PHP and other projects. One button sets it up.
  - Every folder in `~/Sites` gets its own address, such as `blog.localhost`. Add single folders, or a name for a server that runs already. Start and stop everything, one site, or a group of sites and services.
  - New sites: Laravel with React, Vue, Livewire or Svelte, WordPress, Symfony, Drupal, Next.js and more, or a project from Git. The database, `.env`, tables and packages are done for you.
  - PHP versions, for all sites or for one, with limits, Xdebug and an extra `php.ini`. Caddy, Apache or Nginx per site. Apps in Node, Python, Go, Rust, Ruby, Java and .NET run too, with other versions through mise.
  - HTTPS with a certificate that can only vouch for `.localhost`.
  - MariaDB, PostgreSQL, Valkey, Memcached, Meilisearch, RabbitMQ and programs of your own. Look into tables, make backups by hand or every day, and dropping a database keeps a copy. phpMyAdmin if you like.
  - Mail your sites send is caught and shown. Vite, queue, schedule, Reverb and dumps have a switch, and so does a public link through Cloudflare.
  - A second copy of a site on another Git branch, with its own database. Cron jobs. All of it also from the terminal: `ararya dev help`. Coding agents can read it through `ararya mcp`.
  - A guide in three steps the first time, the real logo of every language and framework, and only web projects become sites.
- **AI in Ararya Dev**: ask at the top of the window, or press Explain it at a log or an error. Ararya Assistant looks at your sites and shows a button for what it would do.
- **Every Ararya app over MCP**, for the assistant and for agents such as Claude Code (`ararya mcp`): games, machines, disks, phone, fonts, backups, updates, sites. Reading is free. Anything it wants to do needs your yes, with a button or a notification, and nothing on its list deletes your files.
- **Ararya Updates looks at the AUR, Flatpak, firmware and programs you build from Git.** Update all does them in the right order, or pick one. For a program from Git you see the new commits, and it is pulled and built with the command you wrote down.
- **Installing and updating without a terminal**, in every app. The window shows how far it is, questions become buttons, and you give your password once, in the shell's own dialog. It goes on when you close the window, and tells you when it is done. Before something from the AUR is built you see what it would run.
- **Sign in to Claude Code from Ararya Assistant** with your Claude account, in the browser. No API key.
- **Move a project to the Trash** from Ararya Dev. It first says what is not committed or on no server.
- **Four bar themes**: the bar on the left, at the bottom, on the right or at the top, in Settings, Bar. Its panels, the frame and the notifications follow.
- **Clean up in Ararya Disks**: caches, old packages, crash reports and old logs, with their size. Clean all takes only what makes itself again. The Trash, Steam shaders, packages nothing needs and folders it does not know are yours to pick, and what a running program uses is left alone.
- **More than a chat in Ararya Assistant.**
  - Clear a conversation, or all but the pinned ones, and take it back with Undo. Rename, pin, search, copy and save them as a file.
  - Change an earlier question or ask it again, copy an answer, and go on with one click.
  - Add a text file or what you copied, also by dropping it on the window. Passwords and names are taken out as always.
  - Type `/` for commands such as `/clear`, `/checkup` or `/space`. Choose how long answers are, and write down what it should know about you.
- **Ten color styles from your wallpaper**: tonal spot, vibrant, expressive, fidelity, content, fruit salad, rainbow, neutral, monochrome and smart. Each card shows its real colors, in Settings, Colors.
- **Android in Ararya Emulator**: Google's own emulator with the Play Store, as Android 16, 14 or 11. adb works as soon as it runs, and apps made for ARM phones run too. Install an APK with a button, choose phone or tablet, and keep states to go back to.
- **The setup leaves a healthy computer**: it turns on Bluetooth, the clock from the internet, power modes, compressed memory and weekly SSD care, installs processor fixes and missing fonts, and ends with the check-up. Asks first, or `--ready` for a yes.
- `ararya doctor fix` repairs what the check-up finds, and asks before each one.

### Fixed
- Steam games are shown there with their own name and icon.
- Games are never blurred or dimmed, whatever you choose for other windows.
- The window panel shows its title when no window is active.
- Ararya Updates said it covered the AUR and firmware, but only looked at Arch.
- Repairing Bluetooth or the power modes in Check-up said it worked when their package was missing.
- Check-up called services broken that were only over, or that the shell replaces.

## 1.5.1

### New
- **Ararya Game** (`Super+Shift+G`): your games in one place, from Steam, from Epic, GOG and Amazon through Heroic, from Lutris, and Windows programs you add yourself. Choose how each one runs. Install and remove Proton-GE, DW-Proton and Proton-CachyOS, each checked against its checksum. Turn on GameMode, MangoHud or the NVIDIA card per game, and set what MangoHud shows. Launchers and menus of Windows games are drawn at the size of your screen, with letters that fit, and clicks land where you point.
- **PlayStation** in Ararya Game: choose the folder with your own discs, and it finds out whether each is for PlayStation 1, 2, 3, 4 or PSP. Installed PS3 and Vita games show up too. They run in DuckStation, PCSX2, RPCS3, shadPS4, PPSSPP and Vita3K, which it helps you install. The BIOS and the games are yours to bring.
- **Vulkan and the rest with one button**, under Tools: it asks your graphics cards whether they answer, and sets up what is missing, such as drivers for older games, multilib and GameMode. A terminal shows every step first.
- **Mouse cursor** in Settings, Appearance. Bibata Modern Ice is the new default, unless you had chosen another. Six kinds of Bibata, every theme you have, and four sizes.
- **Screen edges do more**. Hover the right side for sound and light, pull it for the power buttons with Rara beside them, and pull again for the notifications. Quick settings open from the whole lower right. Drag up at the bottom for the launcher, scroll on the right for the volume, and drag a panel back to close it.
- **Notifications are a sidebar** on the right, as high as the screen. Open it by pulling the power buttons, with one long pull from the right edge that brings everything at once, with the bell in the bar, or with `Super+Shift+A`. The top right corner no longer opens it on hover, only when you drag it. The power buttons, sound and light stay to its left, drag them to the right to hide them, and pull the sidebar to bring them back. Quick settings only has the switches now.
- **Shuffle and repeat work with Riflay** in the Media tab, and the time and the lyrics follow it closely. The buttons for 10 seconds back and ahead are gone.
- **Riflay in the tour**: the welcome tour offers the music player to those who do not have it. It comes from its latest release on GitHub, and is checked before it is installed.
- **Rara dances** under the player in the dashboard while music plays, and sleeps when it stops.
- **Sound, network, Bluetooth and battery** open when you point at their icons in the bar, and close when you leave. A click keeps them open.
- **Wallpaper cards have a back**: hold one on `Super+W`, or press `Ctrl+P`, to pin it to the front and choose whether it moves.
- **Touchpad gestures**: 3 fingers up for all workspaces and down for the dashboard, 4 fingers up for the launcher, down for quick settings, left and right for the volume.
- **The panel of a window** is larger, with a live picture and more places to put it. Settings moved from the bar to quick settings.
- **A new visualizer**, drawn on the graphics card, with a glow, peaks that fall and a reflection. Three new styles: Blocks, Ribbon and Orb. Settings shows it live, also without music.
- **Background apps**: the bar shows three at most. The rest are behind a button with their names and menus, and a pin decides which stay in the bar.
- **fastfetch** in the terminal has boxes that are closed on all sides.
- **Games have no border**, round corners or shadow, so only the game is there. This goes for Steam, Minecraft, gamescope and Windows games from Lutris, Heroic or Wine.

### Fixed
- A click on the name of the window in the bar did nothing.
- When you paused the music, the player could switch to another app with nothing to play, and its buttons stopped working.
- HDR made normal apps dim, and black boxes could flicker. Their brightness is now chosen in nits, and starts brighter on laptops.

## 1.5.0

### New
- **Several accounts in Ararya Assistant**: add as many as you like for Google Gemini, Claude Code, Codex, OpenCode and Gemini CLI. You sign in to each one yourself, and you switch between them yourself. Each has its own folder that only you can read, and the accounts you use in a terminal stay as they are.
- **Limits**: how much of your session and week is used, and when it starts again, for Claude Code and Codex. The others do not tell. When a limit is reached, the assistant offers another account.
- **Earlier conversations** are in a list on the left, and go on where they stopped. Under every answer you see how many tokens it took.
- **Full screen** on `Super+A`: the window fills the screen, and the same keys put it back. The notification center moved to `Super+Shift+A`.

### Fixed
- The screen no longer flickers and turns dim when an HDR video goes full screen. HDR is only on when you turn it on in Settings, Displays.

## 1.4.0

### New
- **Ararya Assistant** on `Super+/`: tell it what does not work, and Google Gemini reads the logs and settings that matter, says what the cause is and offers repairs. Nothing runs until you press a button, commands that can delete things only get a copy button, and every step shows exactly what was sent. Your name, passwords, addresses and Wi-Fi names are taken out first, as far as they can be recognized. Check-up has a button that asks it about a finding. Needs a free API key from Google.
- **It works with coding agents you already use**: Claude Code, OpenCode, Codex and Gemini CLI, with your own account there. In the assistant they have no shell and no files, only what the assistant may read, and commands stay buttons. `ararya mcp` offers the same tools to any other agent that speaks MCP.
- **Themes** on `Super+T`: go through them like the wallpapers, and the shell takes the colors at once. Ararya Fonts moved to `Super+Shift+F`.
- **Window panel**: click the title in the bar. It shows the app, size, process and memory, and makes the window float, fill the screen, stay on every workspace, join a tab group, turn see-through, hide from screen sharing or keep the computer awake. It puts it on a half or a corner, on another workspace or screen, and remembers all that for the app.
- **Quick settings** in the bottom right corner: hover it, or `Super+Z`. What came in, Wi-Fi, Bluetooth, keep awake, do not disturb, night light, microphone, recording, power mode, volume and brightness.
- **Media** has a wave that moves with the song, and buttons for shuffle, repeat and 10 seconds back and ahead. The button on top shows the **lyrics**, line by line with the song: from a .lrc file beside it, LRCLIB, or Better Lyrics with KuGou and QQ Music. They get title, artist, album and length, and only once you turn it on.
- **The command `ararya`**: `ararya update`, `ararya install`, `ararya backup`, and `ararya restore`, which deletes all settings and goes back to how the shell comes, after asking and with a backup. Also `ararya doctor`, `ararya ask` and `ararya open`. `ararya help` lists them.
- **Emulator**: sets up virt-manager for you and can show your machines there. States to go back to, copies of a machine, a shared folder for Linux, pause and restart, other discs, a bigger disk, a new name, no internet, and systems other than Windows and Linux.
- **Moving wallpapers**: put an MP4, WebM, MKV, MOV or GIF in Pictures/Wallpapers and choose it like any picture; its colors come along. It plays without sound, and stands still behind a full screen, while locked and on battery. The switches are under Colors.
- **Monitor** says much more: every processor core with its load and clock, on which core a program runs, its processes and threads, where the memory went, disks, network, temperatures and fans.

### Changed
- Wallpapers show on the desktop at once while you go through the list, with your transition, and the one you stop at hangs, with its colors. Turn "Colors follow the wallpaper" off under Colors to keep a fixed theme.
- The visualizer keeps going behind open apps, and shows between and around them. It stops only while something is full screen.
- Thicker window borders.

### Fixed
- Choosing another wallpaper during a transition could leave the earlier one hanging.
- Dolphin: the folder colors in the menu were all the same color, and choosing one changed nothing you could see. Those under "Other" have their own color and sign now, and icons in menus are larger.
- Apps with priority for sound, such as FilmCraft, closed without a word when they played something, if rtkit was installed while the desktop was running. Check-up finds and repairs this now.
- Windows machines could not be shared with virt-manager.
- An old virtual machine did not start when its ISO file was gone.

## 1.3.1

### Changed
- The launcher looks in your files only when you start with `/`. Before, a file could be on top when no app matched, and Enter opened it.

## 1.3.0

### New
- **Gemini in Firefox's sidebar, with a chat of our own** instead of Google's website: the colors and font of the shell, earlier chats, a choice of models. It reads the page you have open, and what you selected in it, when you ask something. Right-click a page or a selection to have it explained or summarized. The button above the text field turns that off. Pages with a password or card field are never read, and it stays out of private windows. Turn it on under Colors in Settings (asks for your password), then connect it with a free API key from Google. Alt+G opens it.

## 1.2.1

### Fixed
- Firefox: on a slow connection Google Gemini showed pieces of words where its icons belong. The icons on your computer now stand in until Google's arrive.

## 1.2.0

### New
- **Installer with a window**: choose apps, colors and wallpapers, and watch it happen. `./install.sh --text` is still there.
- **Check-up** in Settings: 35 checks for what people on Hyprland and Arch run into most, from screen sharing and sleep to NVIDIA and sound. Most come with a button that repairs them.
- **Ararya Hub** on `Super+H`: all Ararya apps and tools in one place, with search.
- **Ararya Fonts** on `Super+T`: see, install and remove fonts, and choose them for the desktop and the terminal.
- **Displays**: arrange screens by dragging them, with a picture of what is on them.
- **Wi-Fi and internet**: campus and office networks (PEAP, TTLS, TLS, eduroam), hotspot, VPN and DNS.
- **Drivers**: checks the graphics drivers, picks the card for apps, and sets up CUDA and Intel NPUs.
- **Wallpapers** to download from Wallpaper-Bank.
- **Firefox** in the style of the shell, without ads and widgets, with DNS from Cloudflare.
- **Neovim** set up for web development.
- **Dolphin** as one clean surface with its own icons, and **VLC** with a modern control bar that fits small windows.
- `Super+Shift+Esc` sends all keys to the app, for virtual machines and remote desktops.
- A 12-hour clock, under Bar in Settings.

### Better
- Uses about a third less memory while idle, and the tray programs for Wi-Fi and Bluetooth no longer run all the time.
- The keyboard layout comes from your system. On AZERTY and similar keyboards the number shortcuts work without Shift.
- Closing the laptop with a screen connected uses only that screen. On a desktop computer `Super+P` can no longer switch off the only screen.
- The power button and `Super+M` open the session menu instead of ending everything at once.
- A film or a game that fills the screen keeps it awake. Picture-in-picture floats in a corner on every workspace, and small dialogs float in the middle.
- Any key wakes a dark screen, and the screen is turned on before the computer sleeps, which some NVIDIA laptops need.
- Search in the list of shortcuts on `Super+K`.
- Brightness keys work with any graphics card, and with external monitors when `ddcutil` is installed.
- Windows of the shell fit on small screens.

### Fixed
- Settings that got cut off by a full disk or a power cut are put back from the last good copy.
- `Print` saves even when the Screenshots folder does not exist, and folders with names in other languages are found.
- `Super+L` locks even when hypridle is not running, and hypridle starts on the first login.
- Restarting the shell no longer leaves a helper program behind.
- App icons in the overview could stay empty right after logging in.
- Panels close when their screen is unplugged. Many smaller things.

## 1.1.0

### New
- **The launcher finds more than apps**: files in your home folder, sums (`15% of 240`), units (`5 mi to km`) and money (`100 usd to idr`), stages, and everything the shell itself can do. `/` looks only through files, and `Ctrl+Enter` shows a file in its folder.
- **Emoji** on `Super+.`: search by name or feeling, and `Enter` types it into the window you came from. The ones you use come first.
- **Screen sharing** has its own dialog now, with live pictures of your screens, windows and workspaces, or an area you draw. It can remember what an app may see.
- **Keyboard**: every window and panel works without a mouse. `Tab`, the arrows, `Enter` and `Esc`, with a ring that shows where you are.
- **Reduce motion** in Settings, under Appearance: things fade instead of moving, also windows and workspaces. GTK apps and websites are asked to do the same.

### Fixed
- Restarting the shell after installing a font keeps the automatic restart after a crash.

## 1.0.0

The first numbered version.

### New
- **Notification center** on `Super+A` or the bell in the bar: what you missed, by app. Buttons and replies still work there, and it survives a restart of the shell.
- **Do not disturb**, for an hour, until the morning, or until you turn it off. Critical notifications still come through.
- **Update button**: new versions of the shell show up in Ararya Updates with what changed, and install with one click.
- Config files you changed yourself stay yours in an update. The new version is put next to them, ending in `.new`.

### Better
- The installer only asks for your password when a package is missing.

### Fixed
- The dashboard no longer shows an empty battery on computers without one.
