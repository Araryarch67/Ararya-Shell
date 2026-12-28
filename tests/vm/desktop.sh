#!/usr/bin/env bash
# desktop.sh DISTRIBUTION : installs Ararya Shell in the machine that make.sh left in this folder, restarts it, logs in like a person would,
# on the login screen or on the console, and takes pictures.
set -euo pipefail
name=$1; here=$(cd "$(dirname "$0")" && pwd); mkdir -p shots; ref=${ARARYA_REF:-}
args=(); [ ! -e vmlinuz ] || args+=(-kernel vmlinuz -append "$(cat cmdline)"); [ ! -e initrd ] || args+=(-initrd initrd); [ ! -e uefi ] || args+=(-bios /usr/share/ovmf/OVMF.fd)
qemu-system-x86_64 -enable-kvm -cpu host -m 10G -smp "$(nproc)" -drive file=disk.img,if=virtio,cache=unsafe,format="$(qemu-img info disk.img | sed -n 's/^file format: //p')" -drive file=seed.img,if=virtio,format=raw \
    -nic user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:2222-:22 -vga none -device virtio-vga,xres=1600,yres=1000 -display none -device virtio-keyboard-pci -audiodev none,id=a -device intel-hda -device hda-duplex,audiodev=a \
    "${args[@]}" -serial file:serial.log -qmp unix:qmp,server=on,wait=off & vm=$!
trap 'kill $vm 2>/dev/null || true' EXIT
in_() { ssh -q -i key -p 2222 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=5 -o ServerAliveInterval=20 rara@127.0.0.1 "$@"; }
shot() { python3 "$here/qmp.py" shot "shots/$1.png"; }
keys() { python3 "$here/qmp.py" keys "$1"; }
up() { for _ in $(seq 75); do ! in_ true || return 0; sleep 4; done; echo "The machine does not answer"; shot 0-stuck; tail -40 serial.log; exit 1; }
up; in_ '! command -v cloud-init >/dev/null || cloud-init status --wait >/dev/null; . /etc/os-release; echo "$PRETTY_NAME, $(uname -r)"'
case $name in
    Fedora|Rocky) in_ 'sudo dnf install -y -q kernel-modules-$(uname -r) || sudo dnf install -y -q kernel-modules' > prepare.log 2>&1;;
    openSUSE) in_ 'sudo zypper -n install curl xz tar gzip; sudo zypper -n install --force-resolution kernel-default; uname -r' > prepare.log 2>&1 || true;;
    Gentoo) in_ "sudo getuto; echo EMERGE_DEFAULT_OPTS=--getbinpkg | sudo tee -a /etc/portage/make.conf; sudo emerge-webrsync -q
        # the kernel of the cloud image has no graphics, the one that people have does
        echo sys-kernel/installkernel dracut grub | sudo tee /etc/portage/package.use/kernel; echo GRUB_CMDLINE_LINUX=\\\"console=ttyS0 console=tty0\\\" | sudo tee -a /etc/default/grub
        find /lib/modules -name \"virtio-gpu*\"; sudo emerge -q --autounmask=y --autounmask-write=y --autounmask-continue=y sys-kernel/gentoo-kernel-bin; ls -la /boot" > prepare.log 2>&1 || true;;
    # no Linux From Scratch can be downloaded. This one has the programs of the books, and nobody to ask for packages
    From-Scratch) in_ 'sudo apt-get update; sudo apt-get install -y network-manager bluez upower udisks2 polkitd pkexec rtkit xz-utils python3; for f in $(ls /usr/bin/apt* /usr/bin/dpkg*); do sudo mv $f $f.gone; done
        sudo rm /etc/os-release; printf "NAME=\"Linux From Scratch\"\nVERSION=13\nID=lfs\nPRETTY_NAME=\"Linux From Scratch 13\"\n" | sudo tee /etc/os-release' > prepare.log 2>&1;;
esac
if [ "$name" = openSUSE ] || [ "$name" = Gentoo ]; then in_ sudo reboot || true; sleep 20; up; in_ "uname -r; ls /dev/dri"; tail -12 prepare.log | cut -c1-200; fi
echo "== the installation"; start=$SECONDS
in_ "bash -c 'export ARARYA_REF=$ref; [ -n \"\$ARARYA_REF\" ] || unset ARARYA_REF; bash <(curl -fsSL https://raw.githubusercontent.com/Araryarch67/Ararya-Shell/${ref:-main}/install.sh) --yes --theme nord < /dev/null'" > install.log 2>&1 || { tail -60 install.log | cut -c1-300; exit 1; }
grep -vE 'copying path|^ *Installing|scriptlet' install.log | tail -32 | cut -c1-240; echo "took $((SECONDS - start)) s"
grep -q "Done\." install.log || { echo "The installer did not come to its end"; exit 1; }
# the image is the one you try Solus with: its user "live" logs in without being asked, which goes away when Solus is installed. A password can only be set once it runs
[ "$name" != Solus ] || in_ 'sudo rm -rf /etc/lightdm; sudo mkdir -p /etc/lightdm; printf "[Seat:*]\nautologin-user=\n" | sudo tee /etc/lightdm/lightdm.conf; sudo pkill -u live; sleep 1; sudo userdel -f live; echo rara:guest | sudo chpasswd' || true
# LightDM shows the session you had last: like somebody who chose ours in its menu
[ "$name" != Solus ] || in_ 'sudo mkdir -p /var/lib/AccountsService/users; printf "[User]\nSession=ararya\nXSession=ararya\nSystemAccount=false\n" | sudo tee /var/lib/AccountsService/users/rara' >/dev/null
echo "== restart"; was=$(in_ cat /proc/sys/kernel/random/boot_id); in_ sudo reboot || true
for _ in $(seq 70); do now=$(in_ cat /proc/sys/kernel/random/boot_id || true); [ -n "$now" ] && [ "$now" != "$was" ] && break; sleep 3; done
# some do not come to the end of their shutdown: then like the reset button
[ -n "$now" ] && [ "$now" != "$was" ] || { echo "It hangs while it restarts"; python3 ../tests/vm/qmp.py reset; sleep 60; }
sleep 25; shot 1-login
if in_ 'pgrep -x "sddm|gdm|gdm3|lightdm|slim" >/dev/null'; then echo "It has a login screen"; keys guest; sleep 1; shot 2-password; keys $'\n'
else echo "It has a console"; keys $'\n'; sleep 2; keys $'rara\n'; sleep 3; keys $'guest\n'; sleep 4; keys "$(in_ 'command -v ararya-session >/dev/null || test -x /usr/local/bin/ararya-session' && if [ "$name" = Guix ]; then echo /usr/local/bin/ararya-session; else echo ararya-session; fi || echo start-hyprland)"; shot 2-console; keys $'\n'; fi
sleep 40; shot 3-desktop
bad=0; t() { if in_ "bash -c '${*:2}'" > out 2>&1; then echo "ok   $1"; else echo "FAIL $1"; head -20 out | cut -c1-300; bad=1; fi; }
hy='export PATH=$HOME/.local/share/ararya/desktop/bin:/usr/local/bin:$PATH; p=$(pgrep -o -x "qs|quickshell|.quickshell-wra"); while IFS= read -r -d "" e; do case $e in XDG_RUNTIME_DIR=*|HYPRLAND_INSTANCE_SIGNATURE=*|DBUS_SESSION_BUS_ADDRESS=*|WAYLAND_DISPLAY=*|GSETTINGS_SCHEMA_DIR=*|XDG_DATA_DIRS=*|DISPLAY=*) export "$e";; esac; done < /proc/$p/environ; : ${XDG_RUNTIME_DIR:=/run/user/$(id -u)}; export XDG_RUNTIME_DIR HYPRLAND_INSTANCE_SIGNATURE=$(ls -t $XDG_RUNTIME_DIR/hypr | head -1);'
echo "== what runs"
t "Hyprland runs" "$hy hyprctl version"
t "its settings have no mistakes" "$hy e=\$(hyprctl configerrors); echo \"\$e\"; [ -z \"\$(echo \$e)\" ]"
t "the shell runs" "$hy qs ipc show | grep -q \"target quick\""
t "its bar is on the screen" "$hy hyprctl layers | grep -qi namespace"
t "the shell finds its programs" "$hy l=\$(qs log | grep \"binary could not be found\" | grep -v systemd-inhibit); echo \"\$l\"; [ -z \"\$l\" ]"
t "sound" "$hy pactl info || wpctl status"
[ "$bad" = 0 ] || in_ "bash -c '$hy ps -ef | grep -iE \"[p]ipewire|[w]ireplumber\"; journalctl --user -b --no-pager 2>/dev/null | grep -iE \"pipewire|wireplumber\" | tail -20; echo \"-- by hand\"; timeout 4 pipewire 2>&1 | head -20; ls -la \$XDG_RUNTIME_DIR'" 2>&1 | cut -c1-240
t "the network" "$hy nmcli -t -f STATE general | grep -q connected || systemctl is-active -q systemd-networkd || pgrep dhcpcd"
in_ "bash -c '$hy hyprctl layers; hyprctl clients | head -12; echo \"-- shell\"; qs log | grep -E \"ERROR|WARN\" | sort | uniq -c | sort -rn | head -25; echo \"-- units\"; systemctl --failed --no-legend; systemctl --user --failed --no-legend; echo \"-- errors\"; sudo journalctl -b -p err --no-pager | tail -25; echo \"-- denied\"; sudo journalctl -b --no-pager | grep -i \"avc.*denied\" | tail -10; echo \"-- check-up\"; ~/.local/bin/ararya doctor < /dev/null'" > desktop.log 2>&1 || true
cat desktop.log | cut -c1-260
in_ 'cat $(ls -t ~/.cache/hyprland/*.txt 2>/dev/null | head -1) /dev/null | head -400; ls -d /run/user/*/hypr/* 2>/dev/null | tail -3; cat $(ls -S /run/user/*/hypr/*/hyprland.log /tmp/run-*/hypr/*/hyprland.log 2>/dev/null | head -1) /dev/null | tail -400' > hyprland.log 2>&1 || true
in_ "bash -c '$hy hyprctl dispatch \"hl.dsp.exec_cmd([[kitty]])\"'" > out 2>&1 || true; sleep 8; shot 4-terminal
# locked, a wrong password, the right one. Nobody may be locked out
in_ "bash -c '$hy hyprctl dispatch \"hl.dsp.exec_cmd([[~/.config/hypr/scripts/lock.sh]])\"'" > out 2>&1 || true; sleep 8; shot 8-lock
locked='pgrep -f "[-]p .*/[a]rarya-lock" >/dev/null'
t "the screen locks" "$locked"
keys $'wrong\n'; sleep 6; t "a wrong password does not open it" "$locked"
keys $'guest\n'; sleep 7; t "your password opens it" "! $locked && ! pgrep -x \"hyprlock|.hyprlock-wrapp\""; shot 9-open
# nothing draws: what do apps say to Hyprland last?
in_ 'for d in ~/.cache/quickshell/crashes/*/; do ls -la $d; for f in $d*; do case $f in *.dmp*|*core*) ;; *) echo "-- $f"; grep -aE "^#[0-9]|ignal" "$f" | head -90;; esac; done; done; env | grep -iE "gst|qt|qml|xdg|ld_|pulse|alsa"; cat /etc/asound.conf ~/.asoundrc; cat /etc/pam.d/login' > crash.log 2>&1 || true
# the apps, each on a screen of its own, to look at their colors, font and icons
app() { in_ "bash -c '$hy hyprctl dispatch \"hl.dsp.focus({ workspace = $2 })\"; hyprctl dispatch \"hl.dsp.exec_cmd([[$3]])\"'" >> apps.log 2>&1 || true; sleep "${4:-12}"; shot "$1"; }
app 5-dolphin 2 dolphin; app 6-vlc 3 "vlc --no-qt-privacy-ask > /tmp/vlc.log 2>&1"; app 7-firefox 4 firefox 20
in_ "bash -c '$hy hyprctl clients | grep -E \"class:|title:\"; ls ~/.local/lib/qt6/plugins/styles; gsettings get org.gnome.desktop.interface color-scheme; gsettings get org.gnome.desktop.interface font-name; busctl --user status org.freedesktop.portal.Desktop 2>&1 | head -3; systemctl --user status xdg-desktop-portal --no-pager 2>&1 | tail -12; ls -la ~/.config/systemd/user; pgrep hypridle || { timeout 15 hypridle > /tmp/idle.log 2>&1; echo \"hypridle ended with \$?\"; tail -25 /tmp/idle.log; loginctl; ls -la /proc/self/exe /bin/login; grep -r . /etc/pam.d/login /etc/pam.d/base-session; ls -la /run/user; }; tail -25 /tmp/vlc.log; coredumpctl info vlc 2>/dev/null | tail -40; grep -h ^style ~/.config/qt?ct/qt?ct.conf; ls ~/.mozilla/firefox ~/.config/mozilla/firefox ~/snap/firefox/common/.mozilla/firefox'" >> apps.log 2>&1 || true; cat apps.log
for w in org.kde.dolphin vlc firefox; do grep -qi "class:.*$w" apps.log && echo "ok   $w opens" || { echo "FAIL $w opens"; bad=1; }; done
if [ "$name" = Slackware ]; then
cat > why.sh <<'W'
d=~/.local/share/ararya/desktop; p=$(pgrep -f 'bin/.?Hyprland' | head -1); ps ax | grep -i hypr | head; echo "pid $p"
while IFS= read -r -d '' x; do case $x in [A-Za-z_]*=*) export "$x";; esac; done < /proc/$p/environ
export XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}; export WAYLAND_DISPLAY=$(ls $XDG_RUNTIME_DIR | grep -m1 -xE 'wayland-[0-9]+'); export PATH=$d/bin:$PATH
echo "== env"; env | sort | cut -c1-300; echo "== nodes"; ls -la /dev/dri /run/opengl-driver /run/opengl-driver/ /run/opengl-driver/lib/gbm $XDG_RUNTIME_DIR; id; uname -r; ulimit -a; mount | grep -E ' /(run|dev|tmp|proc)'; ls -la /usr/share/glvnd/egl_vendor.d /etc/glvnd/egl_vendor.d /usr/share/egl/egl_external_platform.d /etc/egl /etc/drirc /usr/share/drirc.d; cat /etc/ld.so.preload
export EGL_LOG_LEVEL=debug LIBGL_DEBUG=verbose MESA_DEBUG=1
echo "== eglinfo"; timeout 20 eglinfo -B 2>&1 | head -80
echo "== wayland"; WAYLAND_DEBUG=1 timeout 20 eglinfo -B -p wayland 2>&1 | head -150
echo "== software"; LIBGL_ALWAYS_SOFTWARE=1 timeout 20 eglinfo -B -p wayland 2>&1 | head -30
echo "== without the vendors of the system"; __EGL_VENDOR_LIBRARY_DIRS=/run/opengl-driver/share/glvnd/egl_vendor.d timeout 20 eglinfo -B -p wayland 2>&1 | head -30
echo "== clean env"; env -i HOME=$HOME PATH=$PATH XDG_RUNTIME_DIR=$XDG_RUNTIME_DIR WAYLAND_DISPLAY=$WAYLAND_DISPLAY timeout 20 eglinfo -B -p wayland 2>&1 | head -30
echo "== strace"; timeout 30 strace -f -o /tmp/st eglinfo -B -p wayland >/dev/null 2>&1; grep -nvE 'mprotect|munmap|rt_sig|brk\(' /tmp/st | tail -400
W
in_ bash -s < why.sh > why.log 2>&1 || true; fi
exit $bad
