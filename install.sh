#!/usr/bin/env bash
# Installs Ararya Shell on Arch Linux for the user who runs it.
#   ./install.sh                 packages, files, first colors
#   ./install.sh --emulator      the same, with QEMU for Ararya Emulator
#   ./install.sh --no-packages   only files and colors
# Files it replaces are moved to ~/.local/share/ararya/backup-<time> first.
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
conf=${XDG_CONFIG_HOME:-$HOME/.config} data=${XDG_DATA_HOME:-$HOME/.local/share}
backup="$data/ararya/backup-$(date +%Y%m%d-%H%M%S)"
say() { printf '\033[1;36m::\033[0m %s\n' "$*"; }

packages=(
    hyprland hyprlock hypridle hyprpolkitagent quickshell matugen xdg-desktop-portal-hyprland xdg-desktop-portal-gtk
    qt6-multimedia qt6-multimedia-ffmpeg qt6-5compat qt6-svg qt6-wayland qt5-wayland qt5ct qt6ct breeze
    kitty dolphin ark ffmpegthumbs kio-extras fastfetch vim firefox
    pipewire wireplumber pipewire-pulse pavucontrol networkmanager network-manager-applet bluez blueman upower power-profiles-daemon brightnessctl
    grim slurp wl-clipboard wf-recorder hyprsunset tesseract tesseract-data-eng pacman-contrib pciutils libnotify xdg-utils udisks2 restic kdeconnect sshfs dosfstools efibootmgr python gcc pkgconf qt6-base
    adw-gtk-theme tela-circle-icon-theme-standard ttf-material-symbols-variable ttf-iosevka-nerd ttf-jetbrains-mono-nerd noto-fonts noto-fonts-emoji
)
# for Ararya Emulator; about 150 MB, so it is a choice
machines=(qemu-system-x86 qemu-ui-gtk qemu-ui-opengl qemu-audio-pipewire qemu-hw-display-virtio-vga qemu-hw-display-virtio-vga-gl qemu-hw-display-virtio-gpu qemu-hw-display-virtio-gpu-gl qemu-hw-usb-host edk2-ovmf swtpm)

[ "$EUID" -ne 0 ] || { echo "Run this as your normal user, not as root."; exit 1; }
if [ "${1:-}" != "--no-packages" ]; then
    command -v pacman >/dev/null || { echo "This installer needs Arch Linux or a distribution based on it."; exit 1; }
    say "Installing what is missing. pacman shows the list and asks first."
    if [ "${1:-}" = "--emulator" ]; then packages+=("${machines[@]}"); fi
    sudo pacman -S --needed "${packages[@]}"
fi

# put FROM TO: copy a file, keeping what was there before
put() {
    if [ -e "$2" ] && ! cmp -s "$1" "$2"; then
        mkdir -p "$backup/$(dirname "${2#"$HOME"/}")"; cp -a "$2" "$backup/${2#"$HOME"/}"
    fi
    mkdir -p "$(dirname "$2")"; cp "$1" "$2"
}
tree() { (cd "$1" && find . -type f -print0) | while IFS= read -r -d '' f; do put "$1/$f" "$2/${f#./}"; done; }

if [ -d "$conf/quickshell" ] && [ ! -e "$conf/quickshell/modules/drawers/Drawers.qml" ]; then
    say "Moving your other Quickshell setup to $backup"
    mkdir -p "$backup/.config"; mv "$conf/quickshell" "$backup/.config/quickshell"
fi
say "Copying files"
for d in quickshell hypr ararya-lock matugen kitty fastfetch gtk-3.0 gtk-4.0; do tree "$here/config/$d" "$conf/$d"; done
tree "$here/data" "$data"
chmod +x "$conf"/hypr/scripts/*.sh "$conf"/matugen/scripts/* "$conf"/quickshell/scripts/*.{sh,py}
if [ ! -e "$HOME/.vimrc" ]; then put "$here/config/vim/vimrc" "$HOME/.vim/vimrc"; fi
if [ -e "$conf/hypr/hyprland.conf" ]; then
    mkdir -p "$backup/.config/hypr"; mv "$conf/hypr/hyprland.conf" "$backup/.config/hypr/"      # the Lua file takes over
fi
[ -e "$conf/kitty/ararya.conf" ] || printf 'font_family Iosevka Nerd Font\nfont_size 12.0\nbackground_opacity 1.00\n' > "$conf/kitty/ararya.conf"
for f in "$conf/dolphinrc" "$conf/qt6ct/qt6ct.conf" "$conf/qt5ct/qt5ct.conf" "$data/user-places.xbel" "$conf/kdeglobals"; do
    [ ! -e "$f" ] || { mkdir -p "$backup/$(dirname "${f#"$HOME"/}")"; cp -a "$f" "$backup/${f#"$HOME"/}"; }
done
say "Building the Qt style"
"$here/qtstyle/build.sh" || echo "   That did not work; Qt apps use Breeze instead."
python3 -W ignore "$here/tools/qt-look.py" "$HOME"
state=${XDG_STATE_HOME:-$HOME/.local/state}/dolphinstaterc      # which panels Dolphin shows
[ -e "$state" ] || put "$here/config/dolphin/dolphinstaterc" "$state"

font="$data/fonts/SpaceGrotesk[wght].ttf"
if [ ! -e "$font" ]; then
    say "Getting the Space Grotesk font (SIL Open Font License)"
    mkdir -p "$data/fonts"
    if curl -fsSL -o "$font.part" "https://raw.githubusercontent.com/google/fonts/main/ofl/spacegrotesk/SpaceGrotesk%5Bwght%5D.ttf"; then mv "$font.part" "$font"; fc-cache -f "$data/fonts" || true
    else rm -f "$font.part"; echo "   Could not download it. The shell works without it; run this again later."; fi
fi

say "Setting the first colors"
settings="$conf/quickshell/settings.json"
[ -e "$settings" ] || printf '{ "palette": "everblush", "welcome": true }\n' > "$settings"
theme=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("palette", "wallpaper"))' "$settings")
if [ "$theme" != wallpaper ] || [ ! -e "$conf/quickshell/colors.json" ]; then
    [ "$theme" != wallpaper ] || theme=everblush
    python3 "$conf/quickshell/scripts/palette.py" apply "$theme"
fi
[ ! -d "$backup" ] || say "Your old files are in $backup"
say "Done. Log out and choose Hyprland. Rara is waiting to show you around."
