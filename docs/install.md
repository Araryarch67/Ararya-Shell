# Installation in detail

The short version is in the [README](../README.md#install).

![The installer](installer.jpg)

## Get curl

Most systems have it. If yours says `curl: command not found`, run its line:

| Your system | Line |
| --- | --- |
| Debian, Ubuntu, Linux Mint, Pop!_OS, Zorin, Kali | `sudo apt install -y curl` |
| Fedora, Nobara, Rocky Linux, AlmaLinux, RHEL | `sudo dnf install -y curl` |
| openSUSE Tumbleweed | `sudo zypper install curl` |
| Void | `sudo xbps-install -Syu curl bash xz` |
| Alpine | `sudo apk add bash curl`, then type `bash` |
| Gentoo | `sudo emerge --noreplace net-misc/curl` |
| Solus | `sudo eopkg install curl` |

## Notes for your system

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

Type `exit`, log in as that user, and [install](../README.md#install).

</details>

<details>
<summary><b>NVIDIA graphics card</b></summary>

- **Arch:** after the installation run `~/.local/bin/ararya install drivers`.
- **Fedora:** install the driver from [RPM Fusion](https://rpmfusion.org/Howto/NVIDIA) first.
- **Debian, Ubuntu:** install the driver of your system first.
- **Systems that use Nix** ([what is that?](#nix)): only the free driver, nouveau, works. The one from NVIDIA is not set up there.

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

You need Slackware 15.0 or newer, installed in full. Then [install](../README.md#install).

</details>

<details>
<summary><b>Guix System</b></summary>

Add these to the services in your `config.scm`, run `sudo guix system reconfigure` with it, and [install](../README.md#install):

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
NetworkManager, BlueZ, UPower and polkit are good to have. Then [install](../README.md#install): the installer tells you if something is missing.

</details>

<details>
<summary id="nix"><b>What is Nix, and why does the installer use it?</b></summary>

Ararya Shell needs a new Hyprland (0.57) and Quickshell. Arch, Fedora, Debian 14 and Ubuntu 27.04 have them. Most others do not, so the installer gets them from [Nix](https://nixos.org), a collection of programs that works on every system.

- They live in their own folder, `/nix`, and do not mix with your other programs.
- The first download is about 3 GB, and you need about 10 GB of free space.

</details>

## Options

Write these behind the install line:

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

## Your own settings

Write your settings and shortcuts for Hyprland in `~/.config/hypr/custom.lua`. Updates never touch that file.

<details>
<summary><b>If you changed other files</b></summary>

- A config file you changed, such as `hyprland.lua`, stays as it is. The new version is put next to it as `hyprland.lua.new`.
- Changes to the shell's own files in `~/.config/quickshell` are moved to the backup folder.

</details>
