#!/usr/bin/env bash
# virt-manager: the packages exist, libvirt has what the setup turns on, and it takes and starts a machine of Ararya Emulator.
set -euo pipefail
S=${SCRIPTS:-$HOME/.config/quickshell/scripts}; export LC_ALL=C.UTF-8
ok() { echo "ok   $1"; }; no() { echo "FAIL $1"; exit 1; }
mapfile -t need < <(python3 -Ic 'import sys; sys.path.insert(0, sys.argv[1]); import virt; print(*virt.NEED, *virt.MACHINES, sep="\n")' "$S")
sudo pacman -S --needed --noconfirm --noprogressbar "${need[@]}" > /tmp/virt.log 2>&1 || { tail -20 /tmp/virt.log; no "packages"; }
ok "packages"
for u in $(python3 -Ic 'import sys; sys.path.insert(0, sys.argv[1]); import virt; print(*virt.SOCKETS)' "$S") libvirtd.service; do [ -e "/usr/lib/systemd/system/$u" ] || no "there is no $u"; done; ok "services"
[ -e /usr/share/libvirt/networks/default.xml ] || sudo test -e /etc/libvirt/qemu/networks/default.xml && ok "network" || no "there is no default network"
python3 -I "$S/virt.py" state | python3 -c 'import json,sys; d=json.load(sys.stdin); assert d["installed"] and d["steps"][0]["ok"], d' && ok "the page sees it" || no "state"
[ -r /dev/kvm ] && [ -w /dev/kvm ] || sudo chmod 666 /dev/kvm 2>/dev/null || { echo "skip no KVM here"; exit 0; }
# sudo sets the limit for core files to 0, and libvirt may not raise it again: max_core has to be 0 as well
export XDG_RUNTIME_DIR=$(mktemp -d) ARARYA_VMS=$HOME/vmt; chmod 700 "$XDG_RUNTIME_DIR"; mkdir -p ~/.config/libvirt; echo "max_core = 0" > ~/.config/libvirt/qemu.conf; e() { python3 -I "$S/emu.py" "$@"; }; v() { virsh -q -c qemu:///session "$@"; }
# says no, and why: it also ends with an error, which would stop this script
refused() { local said; said=$(e "$@") && return 1; [[ $said == *"running in virt-manager"* ]] || { echo "$said"; return 1; }; }
head -c 1M /dev/zero > /tmp/a.iso
for k in linux windows11 other; do
    e create "My $k" "{\"kind\":\"$k\",\"iso\":\"/tmp/a.iso\",\"ram\":1,\"cpus\":2,\"disk\":8}" | grep -q done || no "create $k"
    e share "My $k" | tee /tmp/share | grep -q done && ok "takes $k" || { cat /tmp/share; no "share $k"; }
done
v start "My linux" && sleep 3 && [ "$(v domstate "My linux")" = running ] && ok "starts it" || no "start"
refused start "My linux" && ok "not in two places at once" || no "two places"
refused trash "My linux" && ok "a running one is not thrown away" || no "trash"
v destroy "My linux"; e rename "My linux" Second | grep -q done && v list --all --name | grep -qx Second && ok "a new name counts in both" || no "rename"
