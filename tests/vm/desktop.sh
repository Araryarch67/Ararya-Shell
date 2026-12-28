#!/usr/bin/env bash
# desktop.sh IMAGE "PREPARE" : installs Ararya Shell in a real machine from the cloud image of a distribution, restarts it,
# logs in on the login screen like a person would, and takes pictures. Needs qemu, cloud-localds and /dev/kvm. Everything stays in this folder.
set -euo pipefail
image=$1 prepare=$2; here=$(cd "$(dirname "$0")" && pwd); mkdir -p shots; ref=${ARARYA_REF:-}
ssh-keygen -qt ed25519 -N "" -f key <<< y >/dev/null
cat > user-data <<U
#cloud-config
users: [{ name: rara, shell: /bin/bash, lock_passwd: false, sudo: "ALL=(ALL) NOPASSWD:ALL", ssh_authorized_keys: ["$(cat key.pub)"] }]
chpasswd: { expire: false, users: [{ name: rara, password: guest, type: text }] }
U
echo 'instance-id: ararya' > meta-data; cloud-localds seed.img user-data meta-data
qemu-img resize -q "$image" 30G
qemu-system-x86_64 -enable-kvm -cpu host -m 8G -smp "$(nproc)" -drive file="$image",if=virtio,cache=unsafe -drive file=seed.img,if=virtio,format=raw \
    -nic user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:2222-:22 -vga none -device virtio-vga,xres=1600,yres=1000 -display none -device virtio-keyboard-pci \
    -serial file:serial.log -qmp unix:qmp,server=on,wait=off & vm=$!
trap 'kill $vm 2>/dev/null || true' EXIT
in_() { ssh -q -i key -p 2222 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=5 -o ServerAliveInterval=20 rara@127.0.0.1 "$@"; }
up() { for _ in $(seq 60); do ! in_ true || return 0; sleep 4; done; echo "The machine does not answer"; tail -20 serial.log; exit 1; }
shot() { python3 "$here/qmp.py" shot "shots/$1.png"; }
up; in_ 'cloud-init status --wait >/dev/null; . /etc/os-release; echo "$PRETTY_NAME, $(uname -r)"'
in_ "$prepare"
echo "== the installation"; start=$SECONDS
in_ "export ARARYA_REF='$ref'; [ -n \"\$ARARYA_REF\" ] || unset ARARYA_REF; bash <(curl -fsSL https://raw.githubusercontent.com/Araryarch67/Ararya-Shell/${ref:-main}/install.sh) --yes --theme nord < /dev/null" > install.log 2>&1 || { tail -40 install.log; exit 1; }
tail -25 install.log; echo "took $((SECONDS - start)) s"
echo "== restart"; boot=$(in_ cat /proc/sys/kernel/random/boot_id); in_ sudo systemctl reboot || true
for _ in $(seq 60); do now=$(in_ cat /proc/sys/kernel/random/boot_id || true); [ -n "$now" ] && [ "$now" != "$boot" ] && break; sleep 3; done
sleep 25; shot 1-login
python3 "$here/qmp.py" keys guest; sleep 1; shot 2-password; python3 "$here/qmp.py" keys $'\n'; sleep 35; shot 3-desktop
bad=0; t() { if in_ "${@:2}" > out 2>&1; then echo "ok   $1"; else echo "FAIL $1"; head -20 out; bad=1; fi; }
echo "== what runs"
hy='export XDG_RUNTIME_DIR=/run/user/$(id -u); export HYPRLAND_INSTANCE_SIGNATURE=$(ls $XDG_RUNTIME_DIR/hypr 2>/dev/null | head -1);'
t "the login screen is on" systemctl is-active display-manager
t "Hyprland runs" "$hy hyprctl version"
t "its settings have no mistakes" "$hy e=\$(hyprctl configerrors); echo \"\$e\"; [ -z \"\$(echo \$e)\" ]"
t "the shell runs" "$hy qs ipc show | grep -q 'target quick'"
t "the bar is on the screen" "$hy hyprctl layers | grep -qi namespace"
t "sound" "$hy pactl info || wpctl status"
t "the network" "nmcli -t -f STATE general | grep -q connected"
in_ "$hy hyprctl layers; hyprctl clients | head -12; echo '-- shell'; qs log | grep -E 'ERROR|WARN' | sort | uniq -c | sort -rn | head -25; echo '-- units'; systemctl --failed --no-legend; systemctl --user --failed --no-legend; echo '-- journal'; journalctl -b -p err --no-pager | tail -25; echo '-- denied'; sudo journalctl -b --no-pager | grep -i 'avc.*denied' | tail -10; echo '-- check-up'; ararya doctor < /dev/null || ~/.local/bin/ararya doctor < /dev/null" > desktop.log 2>&1 || true
cat desktop.log
# the menu, and a terminal: opened with keys that come from the keyboard of the machine
in_ "$hy qs ipc call quick toggle || true; qs ipc show | grep -A3 target | head -60" > ipc.log 2>&1 || true
in_ "$hy hyprctl dispatch 'hl.dsp.exec_cmd(\"kitty\")' || true" ; sleep 6; shot 4-terminal
exit $bad
