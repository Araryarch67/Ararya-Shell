#!/usr/bin/env bash
# Game dependencies for Ararya Shell Settings.
#   gaming.sh list      group|package|1 or 0 (installed)|description
#   gaming.sh install   install what is missing; pacman shows the list and asks first
packages() {
    cat <<'P'
Launchers|steam|Steam and Proton
Launchers|lutris|Epic, GOG, emulators, and other games
Launchers|umu-launcher|Runs Proton outside Steam
Windows games|wine|Runs Windows programs
Windows games|wine-mono|.NET support for Wine
Windows games|wine-gecko|Web views inside Windows programs
Windows games|winetricks|Extra Windows libraries for Wine
Windows games|protontricks|Winetricks for Steam games
Performance|gamemode|Speeds up the system while a game runs
Performance|lib32-gamemode|The same for 32-bit games
Performance|mangohud|FPS and temperature overlay
Performance|lib32-mangohud|The same for 32-bit games
Performance|goverlay|Settings window for MangoHud
Performance|gamescope|Scaling and frame limits for games
Graphics|vulkan-icd-loader|Vulkan
Graphics|lib32-vulkan-icd-loader|Vulkan for 32-bit games
Graphics|vulkan-tools|Checks that Vulkan works
P
    local vendors
    vendors="$(for d in /sys/bus/pci/devices/*; do case "$(cat "$d/class")" in 0x03*) cat "$d/vendor";; esac; done)"
    case "$vendors" in *0x10de*) echo "Graphics|nvidia-utils|NVIDIA driver"; echo "Graphics|lib32-nvidia-utils|NVIDIA driver for 32-bit games"; echo "Graphics|nvidia-prime|Runs a game on the NVIDIA card";; esac
    case "$vendors" in *0x8086*) echo "Graphics|vulkan-intel|Intel Vulkan driver"; echo "Graphics|lib32-vulkan-intel|Intel Vulkan driver for 32-bit games";; esac
    case "$vendors" in *0x1002*) echo "Graphics|vulkan-radeon|AMD Vulkan driver"; echo "Graphics|lib32-vulkan-radeon|AMD Vulkan driver for 32-bit games";; esac
    cat <<'P'
Graphics|lib32-mesa|OpenGL for 32-bit games
Sound and fonts|lib32-pipewire|PipeWire sound for 32-bit games
Sound and fonts|lib32-libpulse|PulseAudio sound for 32-bit games
Sound and fonts|lib32-alsa-plugins|ALSA sound for 32-bit games
Sound and fonts|ttf-liberation|Fonts many games expect
P
}
list() {
    local have; have=" $(pacman -Qq | tr '\n' ' ') "
    packages | while IFS='|' read -r g p d; do
        case "$have" in *" $p "*) echo "$g|$p|1|$d";; *) echo "$g|$p|0|$d";; esac
    done
}
install_all() {
    local missing; mapfile -t missing < <(list | awk -F'|' '$3 == 0 { print $2 }')
    if [ ${#missing[@]} -eq 0 ]; then echo "Everything is already installed."; return; fi
    if ! grep -q '^\[multilib\]' /etc/pacman.conf; then
        echo "The multilib repository is off, and 32-bit packages come from there."
        echo "Turn on [multilib] in /etc/pacman.conf, run 'sudo pacman -Syu', then try again."; return 1
    fi
    echo "Installing ${#missing[@]} packages: ${missing[*]}"; echo
    if ! sudo pacman -S --needed "${missing[@]}"; then
        echo; echo "Not finished. If a download was not found, update first with: sudo pacman -Syu"; return 1
    fi
    if getent group gamemode >/dev/null && ! id -nG "$USER" | grep -qw gamemode; then
        sudo usermod -aG gamemode "$USER" && echo "Added $USER to the gamemode group. It takes effect after you log in again."
    fi
    echo; echo "Done."
}
case "$1" in
    list) list ;;
    install) install_all; echo; read -rp "Press Enter to close " ;;
esac
