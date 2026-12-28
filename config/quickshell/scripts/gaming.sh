#!/usr/bin/env bash
# Game dependencies for Ararya Shell Settings.
#   gaming.sh list      group|package|1 or 0 (installed)|description
#   gaming.sh check     what works: ok|title|note|1 when install repairs it
#   gaming.sh install   install what is missing and set up the rest; shows everything and asks first
conf=${ARARYA_PACMAN_CONF:-/etc/pacman.conf}; arch=; [ ! -e "$conf" ] || arch=1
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
    local have can=""; have=" $(pacman -Qq | tr '\n' ' ') "
    # another distribution: only what it has, under whatever name
    [ -n "$arch" ] || can=" $(packages | cut -d'|' -f2 | xargs pacman -T --offered | tr '\n' ' ') "
    packages | while IFS='|' read -r g p d; do
        case "$have" in *" $p "*) echo "$g|$p|1|$d";; *) case "$arch$can" in 1*|*" $p "*) echo "$g|$p|0|$d";; esac;; esac
    done
}
multilib() { [ -z "$arch" ] || grep -q '^\[multilib\]' "$conf"; }
in_group() { ! getent group gamemode >/dev/null || id -nG "$(id -un)" | grep -qw gamemode; }
maps() { [ "$(sysctl -n vm.max_map_count 2>/dev/null || echo 0)" -ge 1048576 ]; }
sync_() { [ -e "${ARARYA_NTSYNC:-/dev/ntsync}" ] || ! modinfo ntsync >/dev/null 2>&1; }
# what works, not only what is installed: ok|title|note|1 when the button repairs it
check() {
    local cards all names
    all="$(list)"
    if command -v vulkaninfo >/dev/null; then
        cards="$(timeout 15 vulkaninfo --summary 2>/dev/null | sed -n 's/^[[:space:]]*deviceName[[:space:]]*= //p' | grep -vi llvmpipe | sort -u)"
        names="$(echo "$cards" | paste -sd, | sed 's/,/, /g')"
        if [ -z "$cards" ]; then echo "0|Vulkan|No graphics card answers. If a driver was just installed or updated, restart the computer|0"
        elif echo "$all" | grep -q '|nvidia-utils|' && ! echo "$cards" | grep -qi nvidia; then echo "0|Vulkan|Only $names answers, not the NVIDIA card. Look in Settings, Drivers, or restart after an update|0"
        else echo "1|Vulkan|$names|0"; fi
    else echo "0|Vulkan|Cannot be checked until vulkan-tools is installed|1"; fi
    if [ -n "$arch" ]; then if echo "$all" | grep -E '\|lib32-(vulkan|nvidia-utils|mesa)' | grep -q '|0|'; then echo "0|Vulkan for 32-bit games|A driver is missing, so older games do not start|1"; else echo "1|Vulkan for 32-bit games|Older games and launchers use it|0"; fi
    if multilib; then echo "1|32-bit packages|The multilib repository is on|0"; else echo "0|32-bit packages|The multilib repository is off. Steam and older games come from there|1"; fi; fi
    if in_group; then echo "1|GameMode may speed up the computer|You are in its group|0"; else echo "0|GameMode may speed up the computer|You are not in its group yet|1"; fi
    if maps; then echo "1|Memory for large games|Enough pieces of memory are allowed|0"; else echo "0|Memory for large games|Some games stop because too few pieces of memory are allowed|1"; fi
    if sync_; then echo "1|Faster timing for Windows games|NTSync|0"; else echo "0|Faster timing for Windows games|NTSync is in your kernel, but off|1"; fi
}
install_all() {
    local missing steps=(); mapfile -t missing < <(list | awk -F'|' '$3 == 0 { print $2 }')
    multilib || steps+=("turn on the multilib repository in $conf (a copy stays beside it) and update the system")
    [ ${#missing[@]} -eq 0 ] || steps+=("install ${#missing[@]} packages: ${missing[*]}")
    { in_group && [[ " ${missing[*]} " != *" gamemode "* ]]; } || steps+=("add you to the gamemode group")
    maps || steps+=("allow more pieces of memory for large games")
    sync_ || steps+=("turn on NTSync")
    if [ ${#steps[@]} -eq 0 ]; then echo "Everything is ready."; return; fi
    echo "This will:"; printf '  - %s\n' "${steps[@]}"; echo
    read -rp "Continue? [Y/n] " yes; case "$yes" in [nN]*) echo "Nothing was changed."; return;; esac
    local up=-S
    if ! multilib; then
        sudo cp -n "$conf" "$conf.before-ararya"
        # only the two lines of multilib itself, not those of multilib-testing
        if grep -q '^#\[multilib\]' "$conf"; then sudo sed -i '/^#\[multilib\]$/,/^#Include/ s/^#//' "$conf"; else printf '\n[multilib]\nInclude = /etc/pacman.d/mirrorlist\n' | sudo tee -a "$conf" >/dev/null; fi
        multilib || { echo "multilib could not be turned on."; return 1; }
        up=-Syu       # a new repository needs its list, and Arch wants that together with an update
    fi
    if [ ${#missing[@]} -gt 0 ] || [ $up = -Syu ]; then
        if ! sudo pacman $up --needed "${missing[@]}"; then
            echo; echo "Not finished. If a download was not found, update first with: sudo pacman -Syu"; return 1
        fi
    fi
    in_group || { sudo usermod -aG gamemode "$(id -un)" && echo "You are in the gamemode group. It takes effect after you log in again."; }
    maps || { echo "vm.max_map_count = 1048576" | sudo tee /etc/sysctl.d/80-ararya-games.conf >/dev/null; sudo sysctl -q -p /etc/sysctl.d/80-ararya-games.conf; }
    sync_ || { echo ntsync | sudo tee /etc/modules-load.d/ararya-ntsync.conf >/dev/null; sudo modprobe ntsync; }
    echo; echo "Done."; check | awk -F'|' '{ print ($1 ? "  ok    " : "  look  ") $2 ": " $3 }'
}
case "$1" in
    list) list ;;
    check) check ;;
    install) install_all; echo; read -rp "Press Enter to close " || true ;;
esac
