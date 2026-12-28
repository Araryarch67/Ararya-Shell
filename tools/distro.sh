# Other distributions than Arch. install.sh sources this; every step is a function, and "distro" at the end chooses.
#   native   the distribution has Hyprland 0.57 and Quickshell: Fedora (from a COPR), Debian 14 and newer, Ubuntu 27.04 and newer
#   nixos    a module for /etc/nixos
#   nix      everything else: the programs come from Nix, next to the packages of the distribution
osid() { ( ID=linux NAME="" ID_LIKE=""; f=${ARARYA_OS_RELEASE:-/etc/os-release}; [ ! -e "$f" ] || . "$f"; case ${1:-id} in id) echo "$ID";; like) echo " $ID $ID_LIKE ";; name) echo "${NAME:-$ID}";; esac ) }
have() { command -v "$1" >/dev/null 2>&1; }
local_=${ARARYA_LOCAL:-/usr/local}
etc=${ARARYA_ETC:-/etc}

# with the package tool itself: what this installer needs before anything can be translated
raw() {
    if have dnf; then sudo dnf install -y "$@"
    elif have apt-get; then sudo apt-get update && sudo apt-get install -y "$@"
    elif have zypper; then sudo zypper -n install "$@"
    elif have xbps-install; then sudo xbps-install -Sy "$@"
    elif have apk; then sudo apk add "$@"
    elif have emerge; then
        [ -e /var/db/repos/gentoo/profiles/repo_name ] || sudo emerge-webrsync || return 1
        sudo emerge --noreplace --autounmask=y --autounmask-write=y --autounmask-continue=y "$@"
    elif have eopkg; then sudo eopkg install -y "$@"
    elif have slackpkg; then sudo slackpkg -batch=on -default_answer=y install "$@" || [ $? -eq 20 ]
    elif have swupd; then sudo swupd bundle-add "$@"
    elif have guix; then guix install "$@"
    else echo "Install these first: $*"; return 1; fi
}
basics() {
    local lack=()
    have python3 || case "$(osid like)" in *gentoo*) lack+=(dev-lang/python);; *slackware*) lack+=(python3);; *clear-linux*) lack+=(python3-basic);; *guix*) lack+=(python);; *) lack+=(python3);; esac
    for c in curl tar xz; do have $c || case "$c$(osid like)" in xz*debian*|xz*ubuntu*) lack+=(xz-utils);; *) lack+=("$c");; esac; done
    [ ${#lack[@]} -eq 0 ] || { say "Getting ${lack[*]} first"; raw "${lack[@]}"; [ ! -d "$HOME/.guix-profile/bin" ] || export PATH="$HOME/.guix-profile/bin:$PATH"; hash -r; }
}
# "pacman" for the shell: it answers with the package tool that is here
translator() {
    [ -e "$local_/bin/pacman" ] || ! have pacman || { echo "There is another program called pacman: $(command -v pacman). Remove it first."; return 1; }
    local c; sudo mkdir -p "$local_/bin" "$local_/lib/ararya"
    sudo install -m755 "$here/config/quickshell/scripts/compat/pacman" "$local_/lib/ararya/pacman"
    sudo install -m644 "$here/config/quickshell/scripts/compat/names.tsv" "$local_/lib/ararya/names.tsv"
    sudo ln -sfn "$local_/lib/ararya/pacman" "$local_/bin/pacman"; sudo ln -sfn "$local_/lib/ararya/pacman" "$local_/bin/checkupdates"
    # without systemd: the shell's services are looked after by a stand-in, which only the shell sees
    if [ ! -d /run/systemd/system ]; then
        sudo mkdir -p "$local_/lib/ararya/services"; sudo install -m755 "$here/config/quickshell/scripts/compat/services" "$local_/lib/ararya/services.py"
        for c in systemctl systemd-run journalctl systemd-inhibit systemd-ac-power timedatectl hostnamectl; do sudo ln -sfn ../services.py "$local_/lib/ararya/services/$c"; done
    fi
    # sudo does not look in /usr/local/bin on every distribution. A pacman that is there stays
    for c in pacman checkupdates; do [ -e "${ARARYA_USR:-/usr}/bin/$c" ] || sudo ln -sfn "$local_/lib/ararya/pacman" "${ARARYA_USR:-/usr}/bin/$c" 2>/dev/null || true; done
    case ":$PATH:" in *":$local_/bin:"*) ;; *) export PATH="$local_/bin:$PATH";; esac
    hash -r
}
# the settings are written in Lua, which Hyprland reads from 0.57 on
newenough() {
    local v; v=$(pacman -Si hyprland 2>/dev/null | sed -n 's/^Version *: *\([0-9]*:\)\{0,1\}\([0-9.]*\).*/\2/p' | sort -V | tail -1)
    [ -n "$v" ] && [ "$(printf '%s\n0.57\n' "$v" | sort -V | head -1)" = 0.57 ] && pacman -Si quickshell >/dev/null 2>&1
}
copr() {
    local v f="$etc/yum.repos.d/ararya-hyprland.repo"; v=$(. "${ARARYA_OS_RELEASE:-/etc/os-release}"; echo "$VERSION_ID")
    [ ! -e "$f" ] || return 0
    say "Fedora has no Hyprland of its own. It comes from the COPR lionheartp/Hyprland, which people outside of Fedora look after"
    if [ -z "$yes$room" ] && [ -t 0 ]; then local a; read -rp "Add it? [Y/n] " a; case $a in [nN]*) return 1;; esac; fi
    curl -fsSL "https://copr.fedorainfracloud.org/coprs/lionheartp/Hyprland/repo/fedora-$v/lionheartp-Hyprland-fedora-$v.repo" -o "/tmp/ararya-copr.$$" || return 1
    sudo install -Dm644 "/tmp/ararya-copr.$$" "$f"; rm -f "/tmp/ararya-copr.$$"
    sudo rpm --import https://download.copr.fedorainfracloud.org/results/lionheartp/Hyprland/pubkey.gpg || true
}

# ---- what the distributions with Hyprland do not have
fetch() { mkdir -p "$(dirname "$2")"; if curl -fsSL --connect-timeout 15 --retry 3 --retry-all-errors -o "$2.part" "$1"; then mv "$2.part" "$2"; else rm -f "$2.part"; echo "   Could not download ${1##*/}. Run this again later."; return 1; fi; }
extras() {
    local t w; t=$(mktemp -d)
    if ! have matugen; then
        say "Getting matugen, which makes the colors"
        if [ "$(uname -m)" = x86_64 ] && fetch https://github.com/InioX/matugen/releases/download/v4.2.0/matugen-4.2.0-x86_64.tar.gz "$t/m.tgz" && echo "a2e3b50e49ed6439999ba3c252ed04fabd98ee4e9d12e5e5dff2e66370569751  $t/m.tgz" | sha256sum -c --quiet; then
            tar -xzf "$t/m.tgz" -C "$t"; sudo install -m755 "$(find "$t" -name matugen -type f | head -1)" "$local_/bin/matugen"
        else echo "   Without it colors do not follow the wallpaper. The themes work."; fi
    fi
    if ! have starship && [ "$(uname -m)" = x86_64 ]; then
        say "Getting Starship, the prompt of the terminal"
        if fetch https://github.com/starship/starship/releases/download/v1.28.1/starship-x86_64-unknown-linux-musl.tar.gz "$t/s.tgz" && echo "e37c84a07c3ed34da273934c2474380ddac1f1c67a6593051e8a938b04e3e168  $t/s.tgz" | sha256sum -c --quiet; then
            tar -xzf "$t/s.tgz" -C "$t" starship; sudo install -m755 "$t/starship" "$local_/bin/starship"
        else echo "   The terminal keeps its plain prompt."; fi
    fi
    # the wallpaper of the first start: Debian and Ubuntu leave it out of the package
    if [ -z "$(ls /usr/share/hypr/wall*.png 2>/dev/null)" ]; then
        w="$HOME/Pictures"
        [ -n "$(ls "$w/Wallpapers" 2>/dev/null)" ] || { say "Getting a wallpaper"; fetch https://raw.githubusercontent.com/hyprwm/Hyprland/v0.57.2/assets/install/wall0.png "$w/Wallpapers/hyprland.png" || true; }
    fi
    have fd || ! have fdfind || sudo ln -sfn "$(command -v fdfind)" "$local_/bin/fd"
    have qs || ! have quickshell || sudo ln -sfn "$(command -v quickshell)" "$local_/bin/qs"
    local f="$data/fonts" w
    if [ -z "$(fc-list 'Material Symbols Rounded' 2>/dev/null)" ]; then
        say "Getting the icons and the font of the terminal"
        fetch "https://raw.githubusercontent.com/google/material-design-icons/master/variablefont/MaterialSymbolsRounded%5BFILL%2CGRAD%2Copsz%2Cwght%5D.ttf" "$f/MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf" || true
    fi
    if [ -z "$(fc-list 'Iosevka Nerd Font' 2>/dev/null)" ]; then
        local jobs=(); for w in Regular Medium Bold Italic; do fetch "https://raw.githubusercontent.com/ryanoasis/nerd-fonts/v3.5.1/patched-fonts/Iosevka/IosevkaNerdFont-$w.ttf" "$f/IosevkaNerdFont-$w.ttf" & jobs+=($!); done; wait "${jobs[@]}" || true
    fi
    fc-cache -f "$f" 2>/dev/null || true
    if [ ! -d /usr/share/icons/Tela-circle-dark ] && [ ! -d "$data/icons/Tela-circle-dark" ]; then
        say "Getting the icons of the apps (Tela circle)"
        if fetch https://github.com/vinceliuice/Tela-circle-icon-theme/archive/refs/heads/master.tar.gz "$t/i.tgz"; then tar -xzf "$t/i.tgz" -C "$t"; mkdir -p "$data/icons"; bash "$t"/Tela-circle-icon-theme-*/install.sh -d "$data/icons" standard >/dev/null || echo "   Apps use the icons of Breeze."; fi
    fi
    if [ ! -d /usr/share/themes/adw-gtk3 ] && [ ! -d "$data/themes/adw-gtk3" ] && fetch https://github.com/lassekongo83/adw-gtk3/releases/download/v6.5/adw-gtk3v6.5.tar.xz "$t/g.txz"; then mkdir -p "$data/themes"; tar -xJf "$t/g.txz" -C "$data/themes"; fi
    rm -rf "$t"
}

# VLC still comes with Qt 5 on some distributions: the style is built for that one too
older() {
    local f; f=$(find /usr/lib /usr/lib64 -path '*vlc/plugins/gui/libqt_plugin.so' 2>/dev/null | head -1) || true
    [ -n "$f" ] && ldd "$f" | grep -q Qt5Widgets && ! pkg-config --exists Qt5Widgets || return 0
    if have apt-get; then raw qtbase5-dev; elif have dnf; then raw qt5-qtbase-devel; fi >/dev/null 2>&1 || true
}

# ---- NixOS: the system is described in files
nixos() {
    local at="$etc/nixos" t
    [ -e "$at/configuration.nix" ] || { echo "There is no $at/configuration.nix. Add the folder $here/tools/nix to your configuration yourself, then run this again with --no-packages."; return 1; }
    say "Putting Ararya Shell in $at/ararya"
    t=$(mktemp -d); cp "$here"/tools/nix/packages.nix "$t/"; cp "$here/tools/nix/module.nix" "$t/default.nix"; cp -r "$here/config/quickshell/scripts/compat" "$t/compat"; cp -r "$here/qtstyle" "$t/qtstyle"
    # the look of the login screen: downloaded as you, built into the system
    local look; look=$(sed -n 's/^FIRST = "\([^"]*\)".*/\1/p' "$here/config/quickshell/scripts/qylock.py")
    if if have python3; then python3 -I "$here/config/quickshell/scripts/qylock.py" fetch "$look"; else nix-shell -p python3 --run "python3 -I '$here/config/quickshell/scripts/qylock.py' fetch '$look'"; fi; then mkdir -p "$t/login"; cp -r "$data/ararya/qylock/themes/$look" "$t/login/$look"
    else echo "   The login screen has its plain look for now. Run this again later."; fi
    [ -z "$apps" ] || touch "$t/apps"      # Firefox and VLC too
    sudo rm -rf "$at/ararya.old"; [ ! -d "$at/ararya" ] || sudo mv "$at/ararya" "$at/ararya.old"
    sudo mkdir -p "$at"; sudo cp -r "$t" "$at/ararya"; sudo chmod -R a+rX "$at/ararya"; rm -rf "$t"
    if [ -e "$at/flake.nix" ]; then
        if ! grep -q '\./ararya' "$at"/*.nix; then say "You use a flake. Add ./ararya to its modules, git add the folder, rebuild, and run this again with --no-packages."; return 1; fi
    elif ! grep -q '\./ararya\b' "$at/configuration.nix"; then
        sudo cp -a "$at/configuration.nix" "$at/configuration.nix.before-ararya"
        if grep -q '\./hardware-configuration\.nix' "$at/configuration.nix"; then sudo sed -i '0,/\.\/hardware-configuration\.nix/s//.\/hardware-configuration.nix .\/ararya/' "$at/configuration.nix"
        else sudo sed -i '0,/imports *= *\[/s//imports = [ .\/ararya /' "$at/configuration.nix"; fi
        grep -q '\./ararya' "$at/configuration.nix" || { echo "Add ./ararya to the imports in $at/configuration.nix and run this again."; return 1; }
    fi
    say "Building the system. This takes a while the first time"
    # boot and not switch: another desktop that runs now is not taken away
    if [ -e "$at/flake.nix" ]; then set -- --flake "$at"; else set --; fi
    if ! sudo nixos-rebuild "$(if systemctl is-active -q display-manager; then echo boot; else echo switch; fi)" "$@"; then
        [ -e "$at/flake.nix" ] || [ ! -e "$at/configuration.nix.before-ararya" ] || sudo mv "$at/configuration.nix.before-ararya" "$at/configuration.nix"
        echo "NixOS could not build it. Read the lines above. Your configuration is as it was."; return 1
    fi
    # the new programs, also before the next login
    local p=/run/current-system/sw/bin; [ -e "$p/matugen" ] || p=/nix/var/nix/profiles/system/sw/bin
    # and where they keep and find their settings
    if [ -r "${p%/sw/bin}/etc/set-environment" ]; then set +u; . "${p%/sw/bin}/etc/set-environment"; set -u; export PATH="$PATH:$p"; else export PATH="$p:$PATH"; fi; hash -r
}

# ---- everything else: programs from Nix
nixdesk="$data/ararya/desktop"
# fromnix WHAT FOLDER : a bad connection breaks 3 GB more than once. What is already here stays, so every try gets further
fromnix() {
    local try at=/nix free; [ -d /nix ] || at=/
    for try in 1 2 3 4; do
        ! nix-build "$here/tools/nix" -A "$1" -o "$2" || return 0
        free=$(df -Pk "$at" 2>/dev/null | awk 'NR == 2 {print $4}')
        [ "${free:-9999999}" -gt 2000000 ] || { echo "   The disk is full: $((free / 1024)) MB left for /nix. Make room, about 15 GB, and run this again"; return 1; }
        [ $try = 4 ] || { echo "   That broke off. It goes on where it stopped, try $((try + 1)) of 4"; sleep "${ARARYA_WAIT:-15}"; }
    done
    return 1
}
withnix() {
    if ! have nix-build && [ -e "$HOME/.nix-profile/etc/profile.d/nix.sh" ]; then set +u; . "$HOME/.nix-profile/etc/profile.d/nix.sh"; set -u; fi
    if ! have nix-build; then
        say "Getting Nix, which brings programs to any distribution. They live in /nix and leave your packages alone"
        local t; t=$(mktemp); curl -fsSL https://nixos.org/nix/install -o "$t"; sh "$t" --no-daemon --yes; rm -f "$t"
        set +u; . "$HOME/.nix-profile/etc/profile.d/nix.sh"; set -u
    fi
    have nix-build || { echo "Nix could not be installed. Read the lines above."; return 1; }
    say "Getting the programs. That is about 3 GB the first time"
    mkdir -p "$data/ararya"
    fromnix desktop "$nixdesk" && fromnix gl "$data/ararya/gl" || { echo "Nix could not get the programs. Read the lines above, and run this again: it goes on where it stopped."; return 1; }
    # not in ararya/apps: that is where Ararya Store puts what it installs, and it has to be able to write there
    [ ! -L "$data/ararya/apps" ] || rm "$data/ararya/apps"
    local own=() w; for w in firefox vlc; do case $(command -v $w || true) in ""|"$data/ararya/"*) own+=($w);; esac; done
    [ ${#own[@]} != 2 ] || own=(apps)
    [ -z "$apps" ] || [ ${#own[@]} = 0 ] || fromnix "${own[0]}" "$data/ararya/nixapps" || true
    sudo mkdir -p "$etc/ararya"; sudo cp "$nixdesk/share/ararya/packages" "$etc/ararya/packages"
    mkdir -p "$data/fonts" "$data/dbus-1/services"; ln -sfn "$nixdesk/share/fonts" "$data/fonts/ararya-desktop"
    [ ! -L "$data/fonts/ararya" ] || rm "$data/fonts/ararya"        # the place where Ararya Fonts puts yours
    export PATH="$nixdesk/bin:$PATH:$data/ararya/nixapps/bin"; hash -r
    fc-cache -f "$data/fonts" 2>/dev/null || true
    export XDG_DATA_DIRS="$nixdesk/share:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
    . "$nixdesk/share/ararya/env"
}
# what only the distribution can bring: who sits at the computer, network, Bluetooth, and the drivers where Nix looks for them
ground() {
    local want=() on=() u
    case "$(osid like)" in
        *void*) want=(dbus eudev elogind polkit rtkit NetworkManager bluez upower udisks2 mesa-dri chrony); on=(dbus elogind polkitd NetworkManager bluetoothd chronyd);;
        *alpine*|*postmarketos*) want=(dbus elogind polkit-elogind polkit rtkit chrony networkmanager networkmanager-wifi networkmanager-cli bluez upower udisks2 eudev udev-init-scripts linux-pam shadow util-linux util-linux-login e2fsprogs tzdata); on=(chronyd dbus elogind polkit networkmanager bluetooth udev udev-trigger);;
        *gentoo*) want=(sys-apps/dbus sys-auth/polkit sys-auth/rtkit net-misc/networkmanager net-wireless/bluez sys-power/upower sys-fs/udisks); [ -d /run/systemd/system ] || want+=(sys-auth/elogind); on=(dbus elogind NetworkManager bluetooth);;
        *slackware*) :;;       # a full installation has them all
        *solus*) want=(network-manager bluez upower udisks polkit rtkit); on=(NetworkManager bluetooth);;
        *suse*) want=(NetworkManager bluez upower udisks2 polkit pkexec rtkit sddm); on=(NetworkManager bluetooth);;
        *rhel*|*centos*|*fedora*) want=(NetworkManager NetworkManager-wifi bluez upower udisks2 polkit rtkit); on=(NetworkManager bluetooth);;
        *debian*|*ubuntu*) want=(network-manager bluez upower udisks2 polkitd pkexec rtkit sddm); on=(NetworkManager bluetooth);;
        *clear-linux*) want=(network-basic bluetooth desktop-locales); on=(NetworkManager bluetooth);;
    esac
    for u in ${want[@]+"${want[@]}"}; do raw "$u" >/dev/null 2>&1 || echo "   Not available here: $u"; done
    foundation || return 1
    # another program that holds the connection stays, as on Arch
    if [ -d /run/systemd/system ]; then for u in systemd-networkd dhcpcd connman iwd; do ! systemctl is-active -q $u || on=("${on[@]/NetworkManager/}"); done; fi
    for u in ${on[@]+"${on[@]}"}; do
        [ -n "$u" ] || continue
        [ "$u" != elogind ] || [ ! -d /run/systemd/system ] || continue      # systemd has its own
        if [ -d /run/systemd/system ]; then sudo systemctl enable --now "$u" >/dev/null 2>&1
        elif [ -d /etc/sv ] && [ -d /var/service ]; then [ ! -d "/etc/sv/$u" ] || [ -e "/var/service/$u" ] || sudo ln -s "/etc/sv/$u" /var/service/
        elif have rc-update; then sudo rc-update add "$u" default >/dev/null 2>&1 && sudo rc-service "$u" start >/dev/null 2>&1
        elif [ -e "/etc/rc.d/rc.${u,,}" ]; then sudo chmod +x "/etc/rc.d/rc.${u,,}"; fi || echo "   Could not turn on $u"
    done
    # who may use the screen and the sound without logind
    for u in video audio seat; do [ -d /run/systemd/system ] || ! getent group $u >/dev/null || sudo usermod -aG $u "$USER" 2>/dev/null || sudo addgroup "$USER" $u 2>/dev/null || true; done
}
drivers() {
    local u
    # /run is empty after every start. Programs from Nix look there for the drivers, and for the one that may check your password
    sudo mkdir -p "$local_/lib/ararya" "$local_/bin"
    sudo tee "$local_/lib/ararya/boot" >/dev/null <<B
#!/bin/sh
# Written by the installer of Ararya Shell: where programs from Nix look for drivers and for the check of your password
PATH=\$PATH:/usr/bin:/bin:/run/current-system/profile/bin
mkdir -p /run/wrappers/bin
ln -sfn "$(readlink -f "$data/ararya/gl")" /run/opengl-driver
for f in /run/privileged/bin/unix_chkpwd /usr/sbin/unix_chkpwd /sbin/unix_chkpwd /usr/bin/unix_chkpwd /usr/lib/security/unix_chkpwd; do [ ! -x \$f ] || { ln -sfn \$f /run/wrappers/bin/unix_chkpwd; break; }; done
# Linux up to 5.15 in a virtual machine without 3D: the second door to its graphics card can not make pictures, and Hyprland ends. Both lead to the first
case \$(uname -r) in 4.*|5.[0-9].*|5.1[0-5].*) [ -e /dev/dri/card1 ] || ! dmesg | grep -q 'features: -virgl' || ln -sfn card0 /dev/dri/renderD128;; esac
# the ports that you gave to Ararya Dev
[ -d /run/systemd/system ] || [ ! -d /etc/systemd/system/sockets.target.wants ] || $local_/lib/ararya/services/systemctl default
B
    sudo chmod 755 "$local_/lib/ararya/boot"; sudo "$local_/lib/ararya/boot"
    # The lock screen from Nix has the modules of Linux-PAM only, and reads only /etc/pam.d. The rules of the distribution may name others, or be elsewhere
    for u in ararya-lock hyprlock; do
        [ -e "$etc/pam.d/$u" ] || { sudo mkdir -p "$etc/pam.d"; printf '# Written by the installer of Ararya Shell: how its lock screen checks your password\nauth     required pam_unix.so nullok\naccount  required pam_unix.so\n' | sudo tee "$etc/pam.d/$u" >/dev/null 2>&1 || true; }     # Guix System lets nobody write there, and has rules that fit
    done
    if [ -d /run/systemd/system ]; then
        sudo mkdir -p "$etc/systemd/system"
        printf '[Unit]\nDescription=Drivers for the programs of Ararya Shell\nBefore=display-manager.service\n[Service]\nType=oneshot\nExecStart=%s/lib/ararya/boot\n[Install]\nWantedBy=multi-user.target\n' "$local_" | sudo tee "$etc/systemd/system/ararya-boot.service" >/dev/null
        sudo systemctl daemon-reload; sudo systemctl enable ararya-boot >/dev/null 2>&1
    elif have rc-update; then sudo mkdir -p /etc/local.d; sudo ln -sfn "$local_/lib/ararya/boot" /etc/local.d/ararya.start; sudo rc-update add local default >/dev/null 2>&1 || true
    else
        # Guix System runs it when config.scm has the line that the README names
        [ "$(osid)" != guix ] || return 0
        for u in /etc/rc.local /etc/rc.d/rc.local none; do
            [ $u != none ] || { echo "   Let your system run $local_/lib/ararya/boot at every start: the desktop needs it for the drivers."; break; }
            [ -e $u ] || continue; grep -q ararya/boot $u || echo "$local_/lib/ararya/boot" | sudo tee -a $u >/dev/null; sudo chmod +x $u; break
        done
    fi
}
# Nix brings programs, not the ground they stand on. Said by name: on Linux From Scratch everything is built by hand
foundation() {
    local miss=() weak=()
    some() { local x; for x in "$@"; do case $x in /*) [ ! -e "${ARARYA_ROOTDIR:-}$x" ] || return 0;; *) ! have "$x" || return 0;; esac; done; return 1; }
    some dbus-daemon dbus-broker /usr/bin/dbus-daemon || miss+=("D-Bus")
    some /usr/lib/systemd/systemd-logind /lib/systemd/systemd-logind /usr/lib/elogind/elogind /usr/libexec/elogind/elogind /usr/libexec/elogind /lib/elogind/elogind /usr/lib/elogind elogind seatd loginctl || miss+=("systemd-logind, elogind or seatd (who may use the screen)")
    some /etc/pam.d/login /usr/lib/pam.d/login /usr/share/defaults/etc/pam.d/login || miss+=("Linux-PAM with /etc/pam.d/login (without it the lock screen could not let you back in)")
    some /run/privileged/bin/unix_chkpwd /usr/sbin/unix_chkpwd /sbin/unix_chkpwd /usr/bin/unix_chkpwd /usr/lib/security/unix_chkpwd unix_chkpwd || miss+=("unix_chkpwd of Linux-PAM (it checks your password)")
    some udevadm /sbin/udevadm || miss+=("udev")
    some /dev/shm || miss+=("/dev/shm (without it every window stays empty). In /etc/fstab: tmpfs /dev/shm tmpfs nosuid,nodev 0 0")
    some NetworkManager /usr/sbin/NetworkManager || weak+=("NetworkManager (the Wi-Fi list)"); some bluetoothd /usr/lib/bluetooth/bluetoothd /usr/libexec/bluetooth/bluetoothd /usr/lib64/bluez/bluetooth/bluetoothd || weak+=("BlueZ (Bluetooth)")
    some upower || weak+=("UPower (battery)"); some pkexec || weak+=("polkit (password questions in the desktop)");
    [ ${#weak[@]} -eq 0 ] || { say "Works without these, but better with them:"; printf '   %s\n' "${weak[@]}"; }
    some /dev/dri/card0 /dev/dri/card1 /dev/dri/card2 || say "The kernel has no graphics driver running (/dev/dri is empty). The desktop starts only when it has one: look for the driver of your graphics card, or for nomodeset in the settings of the boot loader"
    [ ${#miss[@]} -eq 0 ] || { say "Your system lacks what every desktop stands on. Install these, then run this again:"; printf '   %s\n' "${miss[@]}"; return 1; }
}
session() {
    sudo tee "$local_/bin/ararya-session" >/dev/null <<'S'
#!/bin/sh
# Starts Hyprland with the programs that Nix brought for Ararya Shell
d=${XDG_DATA_HOME:-$HOME/.local/share}/ararya/desktop
[ -e "$d/bin/Hyprland" ] || { echo "Ararya Shell is not installed for this user"; exit 1; }
export PATH="$d/bin:$PATH:/usr/local/bin:${XDG_DATA_HOME:-$HOME/.local/share}/ararya/nixapps/bin:${XDG_DATA_HOME:-$HOME/.local/share}/ararya/more/bin:$HOME/.nix-profile/bin"
[ -d /run/systemd/system ] || export PATH="$PATH:/usr/local/lib/ararya/services:/usr/sbin:/sbin"
export XDG_DATA_DIRS="$d/share:${XDG_DATA_HOME:-$HOME/.local/share}/ararya/nixapps/share:$HOME/.nix-profile/share:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
export XDG_CONFIG_DIRS="${XDG_CONFIG_DIRS:-/etc/xdg}:$d/etc/xdg" XDG_CURRENT_DESKTOP=Hyprland XDG_SESSION_TYPE=wayland
. "$d/share/ararya/env"
[ ! -e "$d/lib/locale/locale-archive" ] || export LOCALE_ARCHIVE="$d/lib/locale/locale-archive"
# Videos in the lock screen and the wallpaper: not with Vulkan. Nix would load the driver of the system for it, whose libraries do not mix with its own
export QT_FFMPEG_DECODING_HW_DEVICE_TYPES="${QT_FFMPEG_DECODING_HW_DEVICE_TYPES:-vaapi}" QT_FFMPEG_ENCODING_HW_DEVICE_TYPES="${QT_FFMPEG_ENCODING_HW_DEVICE_TYPES:-vaapi}"
# a system that names its own places for mouse cursors forgets yours
[ -z "${XCURSOR_PATH:-}" ] || export XCURSOR_PATH="${XDG_DATA_HOME:-$HOME/.local/share}/icons:$XCURSOR_PATH"
[ -e /etc/ssl/certs/ca-certificates.crt ] || export SSL_CERT_FILE="$d/etc/ssl/certs/ca-bundle.crt" NIX_SSL_CERT_FILE="$d/etc/ssl/certs/ca-bundle.crt"
# the system did not run this at its start: Guix System without the line for it in config.scm
[ -e /run/opengl-driver ] || [ ! -t 0 ] || sudo /usr/local/lib/ararya/boot
[ "$(readlink /dev/dri/renderD128)" != card0 ] || export ARARYA_SOFTWARE=1      # see lib/ararya/boot
start=start-hyprland; command -v $start >/dev/null || start=Hyprland
if [ -z "${XDG_RUNTIME_DIR:-}" ]; then XDG_RUNTIME_DIR=/tmp/run-$(id -u); mkdir -pm700 "$XDG_RUNTIME_DIR"; [ -O "$XDG_RUNTIME_DIR" ] || exit 1; export XDG_RUNTIME_DIR; fi
# what D-Bus and systemd start for you, such as the file dialogs, has to find the same places
[ ! -d /run/systemd/system ] || systemctl --user import-environment PATH XDG_DATA_DIRS XDG_CONFIG_DIRS GI_TYPELIB_PATH GSETTINGS_SCHEMA_DIR ${FONTCONFIG_FILE:+FONTCONFIG_FILE} ${SSL_CERT_FILE:+SSL_CERT_FILE NIX_SSL_CERT_FILE} ${LOCALE_ARCHIVE:+LOCALE_ARCHIVE} 2>/dev/null
[ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ] || exec dbus-run-session --config-file="$d/share/dbus-1/session.conf" -- $start
exec $start
S
    sudo chmod 755 "$local_/bin/ararya-session"; sudo mkdir -p "${ARARYA_USR:-/usr}/share/wayland-sessions"
    printf '[Desktop Entry]\nName=Ararya Shell\nComment=Hyprland with Ararya Shell\nExec=%s/bin/ararya-session\nType=Application\nDesktopNames=Hyprland\n' "$local_" | sudo tee "${ARARYA_USR:-/usr}/share/wayland-sessions/ararya.desktop" >/dev/null
    # scripts name these two by their place, which Guix System leaves empty
    [ -e "${ARARYA_USR:-/usr}/bin/python3" ] || { sudo mkdir -p "${ARARYA_USR:-/usr}/bin"; sudo ln -sfn "$nixdesk/bin/python3" "${ARARYA_USR:-/usr}/bin/python3"; }
    [ -e /bin/bash ] || sudo ln -sfn "$(command -v bash)" /bin/bash
    # its wallpapers and examples, where the shell looks for them
    [ -e "${ARARYA_USR:-/usr}/share/hypr" ] || sudo ln -sfn "$nixdesk/share/hypr" "${ARARYA_USR:-/usr}/share/hypr"
    # services of your own session that the distribution does not have
    if [ -d /run/systemd/system ]; then
        local u; mkdir -p "$conf/systemd/user"
        for u in "$nixdesk"/{lib,share}/systemd/user/{hyprland-session,xdg-desktop-portal,pipewire,wireplumber,xdg-document-portal,xdg-permission-store,hyprpolkitagent,dconf}*; do
            [ -f "$u" ] || continue
            [ -e "/usr/lib/systemd/user/${u##*/}" ] || [ -e "/lib/systemd/user/${u##*/}" ] || ln -sfn "$u" "$conf/systemd/user/${u##*/}"
        done
        systemctl --user daemon-reload 2>/dev/null || true
        systemctl --user enable pipewire.socket pipewire-pulse.socket wireplumber.service >/dev/null 2>&1 || true
    fi
    for u in "$nixdesk"/share/dbus-1/services/*{portal,dconf}*; do [ ! -e "$u" ] || [ -e "/usr/share/dbus-1/services/${u##*/}" ] || ln -sfn "$u" "$data/dbus-1/services/${u##*/}"; done
}

# leaves "way" behind: arch, native, nixos or nix
distro() {
    way=arch
    if have pacman && [ ! -L "$local_/bin/pacman" ] && ! grep -q '^ID="\{0,1\}nixos' "${ARARYA_OS_RELEASE:-/etc/os-release}"; then return 0; fi
    say "This is $(osid name). Ararya Shell is made on Arch; elsewhere it is new, so please report what does not work"
    case "$(osid like)" in
        *" nixos "*) way=nixos
            if [ -n "${ARARYA_UPDATE:-}" ] && have qs && diff -q "$here/tools/nix/packages.nix" "$etc/nixos/ararya/packages.nix" >/dev/null 2>&1 && diff -q "$here/tools/nix/module.nix" "$etc/nixos/ararya/default.nix" >/dev/null 2>&1; then return 0; fi
            nixos || exit 1; return 0;;
    esac
    # Silverblue, Bazzite, SteamOS, openSUSE MicroOS and the like
    if [ -e "${ARARYA_ROOTDIR:-}/run/ostree-booted" ] || [ "$(osid)" = steamos ] || case "$(osid)" in *microos*|*aeon*|*kalpa*) true;; *) false;; esac; then echo "This system is read only: programs can not be added to it the usual way, so Ararya Shell can not be installed here. Nothing was changed."; exit 1; fi
    stay
    # an update of the shell alone: nothing to fetch again unless the list of programs changed
    local stamp now; stamp="$data/ararya/programs"; now=$(cat "$here"/tools/nix/*.nix "$here"/qtstyle/* "$here"/config/quickshell/scripts/compat/* | sha256sum | cut -c1-64)
    if [ -n "${ARARYA_UPDATE:-}" ] && [ -e "$nixdesk/bin/qs" ] && [ "$(cat "$stamp" 2>/dev/null)" = "$now" ]; then way=nix; export PATH="$nixdesk/bin:$PATH"; return 0; fi
    basics || exit 1; translator || exit 1
    case "$(osid like)" in *" debian "*|*" ubuntu "*) sudo apt-get update || true;; esac
    # Nobara, Ultramarine and others count like Fedora; RHEL and what is made from it count to 10
    case "$(osid like)" in *" fedora "*) case $(. "${ARARYA_OS_RELEASE:-/etc/os-release}"; echo "${VERSION_ID:-0}") in 4[4-9]|5[0-9]) copr || true;; esac;; esac
    if newenough; then way=native; packages+=(qt6-declarative glib2 breeze-icons gsettings-desktop-schemas); return 0; fi
    way=nix
    if [ "$(osid)" = guix ] && ! have nix-build && [ ! -d /nix ]; then
        say "Guix System is described in its config.scm, which this installer does not touch. Add to its services, then run guix system reconfigure and this again:"
        printf '   %s\n' "(service nix-service-type)" "(service bluetooth-service-type)" "(simple-service 'ararya activation-service-type #~(system \"[ ! -x /usr/local/lib/ararya/boot ] || /usr/local/lib/ararya/boot\"))" "%desktop-services already has NetworkManager, elogind, polkit and UPower"
        exit 1
    fi
    say "$(osid name) has no Hyprland 0.57 with Quickshell, so these programs come from Nix"
    if [ -z "$yes$room" ] && [ -t 0 ]; then local a; read -rp "Go on? It needs about 10 GB on the disk. [Y/n] " a; case $a in [nN]*) echo "Nothing else was changed."; exit 0;; esac; fi
    ground || exit 1; withnix || exit 1; drivers || echo "   Graphics may be slow: the drivers could not be linked. Run this again later."; session; echo "$now" > "$stamp"
}
