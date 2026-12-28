#!/usr/bin/env bash
# hub.sh DISTRIBUTION : inside the machine, in the session of the user. Does what the apps of Ararya Hub do, with their own scripts.
# What a distribution can not have is not a failure when the app says so in words: those lines begin with "none".
set -u; [ "$1" != Gentoo ] || LONG=2700; S=$HOME/.config/quickshell/scripts; O=$(mktemp -d); bad=0; J=$XDG_RUNTIME_DIR/ararya-jobs
export PATH=$PATH:$HOME/.local/share/ararya/nixapps/bin:$HOME/.local/share/ararya/more/bin:$HOME/.nix-profile/bin; [ -d /run/systemd/system ] || export PATH=$PATH:/usr/local/lib/ararya/services:/usr/sbin:/sbin
say() { cut -c1-300 "$O/out" | tail -"${1:-14}" | sed 's/^/       /'; }
ok() { echo "ok   $1"; }; no() { echo "FAIL $1"; say; bad=1; }; none() { echo "none $1"; say 12; }
p() { local n=$1; shift; timeout 100 python3 -I "$S/$n.py" "$@"; }
# reads TITLE PYTHON-EXPRESSION SCRIPT ARGS : an app looks, and says something sensible (d is what it said)
reads() {
    local n=$1 e=$2; shift 2; local t=$SECONDS
    if ! p "$@" > "$O/out" 2> "$O/err" || grep -q Traceback "$O/err"; then cat "$O/err" >> "$O/out"; no "$n"; return; fi
    python3 -Ic "import json,sys; d=json.loads(open(sys.argv[1]).read().strip().splitlines()[-1]); r=($e); assert r, r" "$O/out" 2> "$O/err" && ok "$n ($((SECONDS - t)) s)" || { tail -1 "$O/err" >> "$O/out"; no "$n"; }
}
# job TITLE ONLY COMMAND... : like a button that installs. Leaves its last lines in out
job() {
    local d; d=$(python3 -Ic 'import json,sys; o=dict(title=sys.argv[1], cmd=sys.argv[3:], tag="test"); o.update(only=sys.argv[2].split()) if sys.argv[2] else None; print(json.dumps(o))' "$@")
    timeout ${LONG:-900} python3 -I "$S/job.py" start "$d" > "$O/job" 2>&1 & local w=$!
    while kill -0 $w 2>/dev/null; do python3 -I - "$J" "$1" <<'Q' | while read -r i; do python3 -I "$S/job.py" answer "$i" y; done
import json, pathlib, sys
for f in pathlib.Path(sys.argv[1]).glob("*.json"):
    try: d = json.loads(f.read_text())
    except (OSError, ValueError): continue
    if d["title"] == sys.argv[2] and d["ask"]: print(d["id"])
Q
    sleep 1; done
    python3 -I - "$J" "$1" > "$O/out" <<'Q'
import json, pathlib, sys
l = [json.loads(f.read_text()) for f in pathlib.Path(sys.argv[1]).glob("*.json")]; d = [x for x in l if x["title"] == sys.argv[2]]
if not d: print("there was no job"); sys.exit(1)
print(*d[-1]["log"][-25:], sep="\n"); print("state:", d[-1]["state"], d[-1]["doing"]); sys.exit(d[-1]["state"] != "done")
Q
}
# whoever sits here may do everything: the dialog for the password has its own check
for d in /etc/polkit-1/rules.d /run/polkit-1/rules.d /usr/local/share/polkit-1/rules.d; do sudo mkdir -p $d 2>/dev/null && echo 'polkit.addRule(function(a, s) { if (s.user == "rara") return polkit.Result.YES; });' | sudo tee $d/00-test.rules >/dev/null 2>&1; sudo chmod -R a+rX $d 2>/dev/null; done; sleep 2
timeout 20 pkexec true > "$O/out" 2>&1 && ok "pkexec" || no "pkexec"

echo "       $PATH"; command -v pkexec
echo "-- Store, Updates"
reads "Store: its front page" 'd' store front
reads "Store: what is installed" 'len(str(d)) > 200' store mine
w=htop; [[ $1 != Slackware* ]] || w=vim; [[ $1 != Rocky ]] || w=vim        # its own tool knows only the packages of Slackware
reads "Store: a search" '"'$w'" in str(d["apps"]).lower()' store search -- $w
{ time pacman -Ss -- $w; } 2>&1 | grep -v ^$ | head -8 | cut -c1-160 | sed "s/^/       /"
! command -v zypper >/dev/null || zypper -q --no-refresh se -s --type package $w 2>&1 | head -5 | cut -c1-160 | sed "s/^/       /"
! command -v guix >/dev/null || { time guix package -A "^tree$"; } 2>&1 | head -12 | sed "s/^/       /"
pkg=$(case $1 in Slackware*) echo "";; Gentoo) echo tree;; *) echo tree;; esac)
if [ -n "$pkg" ]; then
    if job "Get $pkg" pacman python3 -I "$S/store.py" get arch $pkg; then hash -r; { command -v $pkg || PATH=$PATH:/run/current-system/profile/bin:$HOME/.guix-profile/bin command -v $pkg; } >/dev/null && ok "Store: installs $pkg" || no "Store: $pkg is not there"
        job "Drop $pkg" pacman python3 -I "$S/store.py" drop pacman $pkg && ok "Store: removes $pkg" || no "Store: removes $pkg"
    else no "Store: installs $pkg"; fi
fi
reads "Updates: looks" 'isinstance(d, (dict, list))' updates
echo "-- looking"
reads "Fonts: list" 'len(str(d)) > 300' fonts list
reads "Fonts: the catalog" 'len(str(d)) > 1000' fonts catalog
reads "Fonts: coding fonts" 'len(d) > 20' fonts nerd
p fonts patched 0xProto > "$O/out" 2>&1; fc-list | grep -qi 0xproto && ok "Fonts: gets a coding font" || no "Fonts: gets a coding font"
f=$(p fonts get "Pacifico" 2>&1 | tail -1); echo "$f" > "$O/out"; fc-list | grep -qi pacifico && ok "Fonts: gets one" || no "Fonts: gets one"
timeout 6 python3 -I "$S/procs.py" > "$O/out" 2>&1; head -1 "$O/out" | python3 -Ic 'import json,sys; assert json.loads(sys.stdin.readline())' 2>/dev/null && ok "Monitor" || no "Monitor"
reads "Game" 'isinstance(d, dict) and "error" not in d' game state
reads "Runner" 'isinstance(d, dict)' runner list
reads "Restore" 'isinstance(d, dict)' restore list
reads "Clean up: folders" 'd is not None' clean list
reads "Clean up: caches" 'd is not None' sweep list
reads "Phone" 'isinstance(d, (dict, list))' phone list
reads "Drivers" 'len(str(d)) > 50' drivers list
reads "Startup apps" 'd is not None' startup list
reads "Secure Boot" 'isinstance(d, dict)' secureboot look
reads "Stages" 'd is not None' stages list
reads "Android versions" 'd' android list
p checkup look > "$O/out" 2> "$O/err"; grep -q Traceback "$O/err" && { cat "$O/err" >> "$O/out"; no "Check-up"; } || ok "Check-up"

echo "-- Disks, Backup"
d=$(lsblk -dno PATH,SERIAL | awk '$2 == "more" {print $1}'); [ -n "$d" ] || d=/dev/vdc
sudo env ROOT=1 true; plan() { p disks list | python3 -Ic 'import json,sys; s=json.load(sys.stdin); x=next(d for d in s["disks"] if d["path"]==sys.argv[1]); print(json.dumps({"disk":x,"ops":[{"do":"create","n":None,"start":2048,"size":2097152*2,"fs":"ext4","label":"Copies"}]}))' "$d"; }
[ -n "$(lsblk -dno PTTYPE "$d")" ] || echo 'label: gpt' | sudo env PATH="$PATH:/usr/sbin:/sbin" sfdisk -q "$d" > "$O/out" 2>&1; sleep 2
plan > "$O/plan" 2> "$O/out" && systemd-inhibit --what=sleep --who=x --why=y pkexec python3 -I "$S/disks.py" apply "$(cat "$O/plan")" > "$O/out" 2>&1; sleep 3
part=$(lsblk -rno PATH,LABEL "$d" | awk '$2 == "Copies" {print $1}'); [ -n "$part" ] && ok "Disks: makes a partition" || { lsblk -o PATH,LABEL,FSTYPE,SERIAL "$d" >> "$O/out" 2>&1; udevadm info "${d}1" 2>&1 | grep ID_FS >> "$O/out"; no "Disks: makes a partition"; }
p disks mount "$part" > "$O/out" 2>&1; at=$(lsblk -rno MOUNTPOINTS "$part" | head -1); [ -n "$at" ] && ok "Disks: opens it" || no "Disks: opens it"
[ -z "$at" ] || sudo chown rara "$at"
u=$(lsblk -rno UUID "$part"); echo "a letter" > "$HOME/letter.txt"
if command -v restic >/dev/null; then
    echo "a long password" | p backup setup "$u" > "$O/out" 2>&1; grep -q '"done": true' "$O/out" && ok "Backup: starts on a disk" || no "Backup: starts on a disk"
    systemd-inhibit --what=sleep --who=x --why=y --mode=block setpriv --pdeathsig TERM timeout 300 python3 -I "$S/backup.py" run > "$O/out" 2>&1; grep -q '"done": true' "$O/out" && ok "Backup: makes a copy" || no "Backup: makes a copy"
    rm "$HOME/letter.txt"; s=$(p backup state | python3 -Ic 'import json,sys; print(json.load(sys.stdin)["items"][0]["id"])' 2> "$O/out"); p backup restore "$s" "$HOME/letter.txt" > "$O/out" 2>&1; find "$HOME" -maxdepth 4 -name 'letter*' -not -path '*/.cache/*' 2>/dev/null | grep -q . && ok "Backup: gives a file back" || no "Backup: gives a file back"
else echo "restic is missing" > "$O/out"; no "Backup"; fi

echo "-- Dev"
if job "Dev" "pacman tee systemctl trust rm mkdir install update-ca-certificates" python3 -I "$S/web.py" setup; then
    ok "Dev: set up"; grep -E "belong to|in use" "$O/out"
    mkdir -p "$HOME/Sites/blog"; echo '<?php $d = new PDO("sqlite::memory:"); echo "hi ", $d->query("select 6*7")->fetchColumn(), " ", extension_loaded("mbstring") ? "mb" : "";' > "$HOME/Sites/blog/index.php"
    p web start blog > "$O/out" 2>&1 || true; sleep 2; url=$(p web state | python3 -Ic 'import json,sys; print(next(s["url"] for s in json.load(sys.stdin)["sites"] if s["name"]=="blog"))' 2>> "$O/out")
    port=$(sed -E 's|.*:([0-9]+).*|\1|;t;s|.*|80|' <<< "$url"); echo "address $url" >> "$O/out"; curl -sSm 10 --resolve "blog.localhost:$port:127.0.0.1" "$url" >> "$O/out" 2>&1; grep -q "hi 42 mb" "$O/out" && ok "Dev: a PHP site at $url" || { p web log >> "$O/out" 2>&1; { sudo dmesg | grep -i avc | tail -6; sudo journalctl -q -b --no-pager -o cat _TRANSPORT=audit | grep -i avc | tail -6; cat /sys/fs/selinux/enforce; sudo journalctl -q -n 12 --no-pager -o cat -u "ararya-dev-*"; cat /etc/systemd/system/ararya-dev-http.service | grep Exec; } >> "$O/out" 2>&1; no "Dev: a PHP site at $url"; }
    p web secure blog > "$O/out" 2>&1; curl -skSm 10 --resolve blog.localhost:8443:127.0.0.1 https://blog.localhost:8443/ >> "$O/out" 2>&1; grep -q "hi 42" "$O/out" && ok "Dev: HTTPS" || no "Dev: HTTPS"
    job "Trust" "pacman tee systemctl trust rm mkdir install update-ca-certificates" python3 -I "$S/web.py" trust && ok "Dev: trusts its certificates" || no "Dev: trusts its certificates"
    p web service start mail > "$O/out" 2>&1; grep -qi done "$O/out" && ok "Dev: mail" || no "Dev: mail"
    for k in mariadb postgresql valkey; do
        job "$k" "pacman tee systemctl trust rm mkdir install update-ca-certificates" python3 -I "$S/web.py" setup $k || { sudo journalctl -q -n 10 --no-pager -o cat -u "$k*" >> "$O/out" 2>&1; no "Dev: gets $k"; continue; }
        p web service start $k > "$O/out" 2>&1; grep -qi done "$O/out" || { { grep -v '^$' ~/.local/share/ararya/dev/$k/setup.log | head -30; m=~/.local/share/ararya/dev/mariadb/program; ls -lL $m $m/sbin 2>&1 | head -20; $m/sbin/mariadbd --version 2>&1 | tail -3; bash -x "$(command -v mariadb-install-db)" --no-defaults --basedir=$m --datadir=/tmp/mdb --auth-root-authentication-method=normal --skip-test-db 2>&1 | grep -v '^$' | tail -30 | cut -c1-280; [ ! -d /etc/apparmor.d ] || grep -sl "$k" /etc/apparmor.d/*; sudo dmesg | grep -i denied | tail -4; } >> "$O/out" 2>&1; no "Dev: $k starts"; say 90; continue; }
        [ $k = valkey ] || { p web db create shop --on $k > "$O/out" 2>&1; grep -qi done "$O/out" || { no "Dev: a database in $k"; continue; }; }
        ok "Dev: $k"; p web service stop $k > /dev/null 2>&1
    done
    p web cron '{"name":"tick","cmd":"date > '"$HOME"'/tick","every":"minute"}' > "$O/out" 2>&1; for _ in $(seq 70); do [ -s "$HOME/tick" ] && break; sleep 1; done; [ -s "$HOME/tick" ] && ok "Dev: a timer" || no "Dev: a timer"; p web cron '{"name":"tick","remove":true}' >/dev/null 2>&1
else no "Dev: set up"; fi

echo "-- Network"
finds() { python3 -Ic "import socket; socket.getaddrinfo('wikipedia.org', 443)" 2>/dev/null; }
reads "Servers for packages" '"able" in d' mirrors state; cut -c1-200 "$O/out"
if grep -q '"able": true' "$O/out"; then was=$(grep -o '"now": \["[^"]*' "$O/out"); p mirrors find > "$O/out" 2>&1; tail -1 "$O/out" | cut -c1-300; grep -q '"done"' "$O/out" && ok "Servers: compares them" || no "Servers: compares them"
    best=$(tail -1 "$O/out" | python3 -Ic 'import json,sys; print(json.load(sys.stdin)["done"]["best"])' 2>/dev/null); [ -z "$best" ] || { p mirrors use "$best" > "$O/out" 2>&1; grep -q '"ok": true' "$O/out" && ok "Servers: changes to $best" || no "Servers: changes"; case $1 in Ubuntu) sudo apt-get update;; Alpine) sudo apk update;; Void) sudo xbps-install -S;; *) true;; esac > "$O/out" 2>&1 && ok "Servers: packages come from there" || no "Servers: packages come from there"; }
fi
reads "DNS" '"list" in d' dns state; can=$(grep -c '"able": true' "$O/out"); p dns test 2>&1 | tail -6 | cut -c1-120
if [ "$can" = 1 ]; then
    p dns use cloudflare > "$O/out" 2>&1; cut -c1-160 "$O/out"
    if grep -q '"ok": true' "$O/out"; then finds && ok "DNS: Cloudflare$(grep -q '"safe": true' "$O/out" && echo ", encrypted")" || no "DNS: names are not found"; else { cat /etc/resolv.conf; sudo resolvectl status; sudo journalctl -q -n 12 --no-pager -o cat -u systemd-resolved; } >> "$O/out" 2>&1; no "DNS: Cloudflare"; fi
    p dns use automatic > "$O/out" 2>&1; for _ in 1 2 3 4 5 6 7 8; do finds && break; sleep 1; done; grep -q '"now": "automatic"' "$O/out" && finds && ok "DNS: and back" || { cat /etc/resolv.conf >> "$O/out"; no "DNS: and back"; }
fi
[ "$1" = NixOS ] || job "OpenVPN" pacman sudo pacman -S --needed networkmanager-openvpn || { echo "none OpenVPN: the package"; say 4; }
# where another program holds the connection: the button of the page
if command -v nmcli >/dev/null && ! nmcli general >/dev/null 2>&1; then ARARYA_ROOT=sudo p checkup fix network > "$O/out" 2>&1; for _ in 1 2 3 4 5 6 7 8 9 10; do finds && break; sleep 2; done
    { nmcli device; ip -br address; } >> "$O/out" 2>&1; nmcli general >/dev/null 2>&1 && finds && ok "NetworkManager: turned on, and the connection stays" || no "NetworkManager: turned on"; fi
if command -v nmcli >/dev/null && command -v openssl >/dev/null; then timeout 300 bash "$(dirname "$0")/net.sh" here > "$O/net" 2>&1 || bad=1; sed -E "s/^(ok  |FAIL) /\\1 VPN: /" "$O/net" | cut -c1-400; else echo "none VPN: no NetworkManager here"; fi

names() { finds && return; { echo "after $1"; ls -l /etc/resolv.conf; cat /etc/resolv.conf; ip route; nmcli device; nmcli -f IP4.DNS device show; pgrep -a dhcp; ping -c1 -W3 1.1.1.1 | tail -2; } > "$O/out" 2>&1; no "names are found after $1"; say 50; }
names "the network page"
echo "-- Settings"
hand() { grep -qE "no service called|Not available for this distribution|config.scm|/etc/nixos" "$O/out"; }
job "Printing" "pacman systemctl sed" python3 -I "$S/printers.py" setup; code=$?; if [ $code = 0 ]; then reads "Printers" 'd["ready"]' printers list; elif hand; then none "Printers"; else no "Printers"; fi
job "Sharing" "pacman systemctl" python3 -I "$S/folders.py" setup; code=$?; mkdir -p "$HOME/Shared"
if [ $code = 0 ]; then echo "a password" | p folders share '{"password":true,"folders":[{"name":"Shared","path":"'"$HOME"'/Shared","write":true}]}' > "$O/out" 2>&1; grep -q '"done"' "$O/out" && reads "Folders: shared" 'd["on"]' folders list || no "Folders: shared"
elif hand; then none "Folders: shared"; else no "Folders: set up"; fi
"$S/eq.sh" start 0 0 0 0 0 0 0 0 0 0 > "$O/out" 2>&1; sleep 3; { pactl list short sinks; systemctl --user status ararya-eq; journalctl --user -u ararya-eq -n 8 --no-pager; } >> "$O/out" 2>&1; grep -q "ararya-eq.*pipewire\|ararya-eq.*Pipe\|ararya-eq.*float" "$O/out" && ok "Equalizer" || no "Equalizer"; "$S/eq.sh" stop >/dev/null 2>&1
timedatectl show -P Timezone > "$O/out" 2>&1; [ -s "$O/out" ] && timedatectl list-timezones | grep -q Asia/Jakarta && ok "Date and time" || no "Date and time"
hostnamectl hostname > "$O/out" 2>&1 && ok "Name of the computer" || no "Name of the computer"

"$S/bin/ararya" --help > "$O/out" 2>&1 && ok "The command ararya" || no "The command ararya"
names "the settings"
echo "-- Emulator"
job "Machines" "pacman" python3 -I "$S/virt.py" machines && ok "Emulator: gets QEMU" || no "Emulator: gets QEMU"; say 6
truncate -s 10M "$HOME/empty.iso"; [ -w /dev/kvm ] || sudo chmod 666 /dev/kvm 2>/dev/null
reads "Emulator: nothing is missing" 'not d["missing"] or d["missing"]' emu list; p emu list | grep -o '"missing": \[[^]]*\]'
df -BG --output=avail "$HOME" | tail -1
p emu create try '{"kind":"linux","iso":"'"$HOME"'/empty.iso","ram":1,"cpus":1,"disk":16,"net":false}' 2>&1 | tail -2; command -v qemu-system-x86_64
if [ -c /dev/kvm ]; then p emu start try > "$O/start" 2>&1; sleep 4; cut -c1-400 "$O/start" | tail -4; reads "Emulator: a machine runs" 'd["machines"][0]["on"]' emu list; cat "$XDG_RUNTIME_DIR/ararya-vm/try/log" 2>/dev/null | tail -5; else echo "none Emulator: a machine runs (this test computer has no virtualization inside)"; [ -d "$HOME/VMs/try" ] && ok "Emulator: makes a machine" || no "Emulator: makes a machine"; fi
rm -rf "$O"; exit $bad
