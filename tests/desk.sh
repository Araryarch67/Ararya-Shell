#!/usr/bin/env bash
# USB drives, partitions at every start, startup apps, looking into files, printers and network folders, on made-up ones.
set -euo pipefail
S=${SCRIPTS:-$HOME/.config/quickshell/scripts}
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export HOME=$T/home XDG_CONFIG_HOME=$T/home/.config XDG_DATA_HOME=$T/home/.local/share XDG_CONFIG_DIRS=$T/xdg XDG_DATA_DIRS=$T/share XDG_RUNTIME_DIR=$T/run W=$T PATH=$T/bin:/usr/bin LC_ALL=C.UTF-8
mkdir -p "$HOME" "$T"/{bin,run,xdg/autostart,share/applications,samba,keep,room}; unset HYPRLAND_INSTANCE_SIGNATURE PKEXEC_UID
ok() { echo "ok   $1"; }; no() { echo "FAIL $1"; exit 1; }
is() { python3 -Ic "import json,sys; d=json.loads(sys.stdin.read().strip().split('\n')[-1]); sys.exit(not ($1))"; }
play() { cat > "$T/bin/$1"; chmod +x "$T/bin/$1"; }

play systemctl <<'X'
#!/bin/bash
echo "systemctl $*" >> "$W/log"
case "$*" in *autostart.target*) exit 1;; "is-active "*) echo active;; esac
X
echo "== usb"
play lsblk <<'X'
#!/bin/bash
[[ $* == *NAME* ]] || { echo "without NAME lsblk gives no tree" >&2; exit 1; }
m=null; [ -e "$W/in" ] && m="\"$W/stick\""
echo '{"blockdevices":[{"name":"nvme0n1","path":"/dev/nvme0n1","type":"disk","fstype":null,"size":9,"rm":false,"hotplug":false,"mountpoints":[null],"children":[]},
{"name":"sdz","path":"/dev/sdz","type":"disk","fstype":null,"size":64000000,"rm":true,"hotplug":true,"vendor":"Acme","model":"Stick","mountpoints":[null],"children":[{"name":"sdz1","path":"/dev/sdz1","type":"part","fstype":"vfat","label":"PHOTOS","partlabel":null,"size":64000000,"fsavail":null,"mountpoints":['$m']},{"name":"sdz2","path":"/dev/sdz2","type":"part","fstype":"crypto_LUKS","label":null,"partlabel":null,"size":1000,"fsavail":null,"mountpoints":[null]}]},
{"name":"sdy","path":"/dev/sdy","type":"disk","fstype":null,"size":64,"rm":false,"hotplug":true,"mountpoints":[null],"children":[{"name":"sdy1","path":"/dev/sdy1","type":"part","fstype":"ext4","size":64,"mountpoints":["/"]}]}]}'
X
play udisksctl <<'X'
#!/bin/bash
echo "udisksctl $*" >> "$W/log"
case $1 in mount) touch "$W/in"; echo "Mounted $3 at $W/stick";; unmount) [ ! -e "$W/busy" ] || { echo "Error unmounting $3: GDBus.Error:org.freedesktop.UDisks2.Error.DeviceBusy: Error unmounting $3: target is busy" >&2; exit 1; }; rm "$W/in";;
unlock) [ "$(cat "$5")" = secret ] || { echo "Error unlocking $3: GDBus.Error:org.freedesktop.UDisks2.Error.Failed: Failed to activate device: Operation not permitted" >&2; exit 1; }; echo "Unlocked $3 as /dev/dm-7.";; esac
X
play xdg-open <<< '#!/bin/sh
echo "open $1" >> "$W/log"'
mkdir "$T/stick"; u() { python3 -I "$S/usb.py" "$@"; }
u list | is 'len(d) == 1 and d[0]["name"] == "PHOTOS" and [v["locked"] for v in d[0]["vols"]] == [False, True]' && ok "sees the stick, and neither the disk inside nor the one the system runs from" || no "usb list"
u open /dev/sdz1 | is 'd["done"]'; sleep .2; grep -q "open $T/stick" "$T/log" && ok "opens it" || no "usb open"
touch "$T/busy"; (cd "$T/stick" && exec sleep 5) & sleep .3; u eject /dev/sdz | is '"Still used by sleep" in d["error"]' && ! grep -q power-off "$T/log" && ok "does not let go while something uses it, and says what" || no "busy"
rm "$T/busy"; u eject /dev/sdz | is 'd["done"]' && grep -q "power-off -b /dev/sdz" "$T/log" && ok "lets go of it, then switches it off" || no "eject"
echo wrong | u unlock /dev/sdz2 | is 'd["error"] == "That is not the password"' && echo secret | u unlock /dev/sdz2 | is 'd["done"]' && ok "opens a locked one with its password" || no "unlock"
u eject /dev/nvme0n1 | is '"error" in d' && u open /dev/sdy1 | is '"error" in d' && ok "leaves the disks of the system alone" || no "guard"

echo "== partitions at every start"
export ARARYA_PATH=$PATH ARARYA_FSTAB=$T/fstab ARARYA_ROOM=$T/room ARARYA_KEEP=$T/keep
printf '# my own\nUUID=1111 / ext4 rw 0 1\n' > "$T/fstab"; cp "$T/fstab" "$T/fstab.was"
play lsblk <<'X'
#!/bin/bash
p() { echo '{"name":"'$1'","path":"/dev/'$1'","type":"part","partn":'$2',"start":2048,"size":1048576000,"fstype":"'$3'","label":"'$4'","partlabel":null,"uuid":"'$5'","partuuid":"","parttype":"","fsused":null,"mountpoints":['$6'],"pkname":"sda","model":null,"tran":null,"rm":false,"hotplug":false,"ro":false,"serial":null,"pttype":"gpt","ptuuid":"x","log-sec":512}'; }
m() { grep -qx "$1" "$W/mounted" 2>/dev/null && echo "\"$W/room/$2\"" || echo null; }
echo '{"blockdevices":[{"name":"sda","path":"/dev/sda","type":"disk","size":4194304000,"fstype":null,"label":null,"partlabel":null,"uuid":null,"partuuid":null,"parttype":null,"partn":null,"start":null,"fsused":null,"mountpoints":[null],"model":"Disk","tran":"sata","rm":false,"hotplug":false,"ro":false,"serial":"1","pttype":"gpt","ptuuid":"x","log-sec":512,"children":['$(p sda1 1 ext4 root 1111 '"/"'),$(p sda2 2 ntfs Windows AAAA "$(m sda2 Windows)"),$(p sda3 3 ext4 Games BBBB "$(m sda3 Games)")']}]}'
X
play mount <<'X'
#!/bin/bash
echo "mount $*" >> "$W/log"; d=${@: -2:1}; [[ $d != /dev/sda2 || ! -e $W/dirty || $* == *ro,* ]] || { echo "mount: $6: can't read superblock on /dev/sda2. ntfs3: volume is dirty" >&2; exit 32; }; echo "${d#/dev/}" >> "$W/mounted"
X
play umount <<'X'
#!/bin/bash
n=sda3; [[ $1 != *Windows ]] || n=sda2; sed -i "/^$n$/d" "$W/mounted"
X
play findmnt <<< '#!/bin/sh
exit 0'
d() { python3 -I - "$S/disks.py" "$@" <<'P'
import os, runpy, sys
os.geteuid = lambda: 0; sys.argv = sys.argv[1:]; runpy.run_path(sys.argv[0], run_name="__main__")
P
}
if d always /dev/sda3 on > "$T/o" && grep -q "^UUID=BBBB $T/room/Games ext4 rw,nosuid,nodev,nofail,x-systemd.device-timeout=10s 0 0$" "$T/fstab"; then ok "is there at every start, and the computer also starts without it"; else cat "$T/o" "$T/fstab"; no "always"; fi
sed -i 's/sda3 3 ext4 Games/sda3 3 ext4 "Ga\\\\nUUID=9 \/etc ext4 rw 0 0"/' "$T/bin/lsblk"; d always /dev/sda3 off > /dev/null; d always /dev/sda3 on > "$T/o" && ! grep -q "^UUID=9" "$T/fstab" && grep -q "nosuid,nodev" "$T/fstab" && ok "a disk with a trick in its name gets no line of its own in fstab" || { cat "$T/o" "$T/fstab"; no "injection"; }
d always /dev/sda3 off > /dev/null; sed -i 's/"Ga.*0 0" BBBB/Games BBBB/' "$T/bin/lsblk"; d always /dev/sda3 on > /dev/null
touch "$T/dirty"; cp "$T/fstab" "$T/one"; d always /dev/sda2 on > "$T/o" || true; is 'd["dirty"] and "Fast Startup" in d["error"]' < "$T/o" && cmp -s "$T/fstab" "$T/one" && ok "a Windows that sleeps is not written to, and nothing is noted down" || { cat "$T/o"; no "dirty"; }
d always /dev/sda2 ro | is 'd["done"]' && grep -Eq "^UUID=AAAA $T/room/Windows ntfs3? ro,nosuid,nodev,uid=[0-9]+" "$T/fstab" && ok "but can be there for reading" || no "read only"
d list | is '[p["always"] for p in d["disks"][0]["parts"]] == ["", "ro", "on"]' && ok "the window knows" || no "known"
d always /dev/sda1 on > "$T/o" && no "system" || ok "the partition of the system stays out of it"
d always /dev/sda2 off | is 'd["done"]' && d always /dev/sda3 off | is 'd["done"]' && cmp -s "$T/fstab" "$T/fstab.was" && ls "$T/keep"/fstab-* > /dev/null && ok "taken off again, fstab is what it was, and the old ones are kept" || { cat "$T/fstab"; no "off"; }

echo "== startup apps"
s() { python3 -I "$S/startup.py" "$@"; }
printf '[Desktop Entry]\nName=Tray\nExec=true --tray\n' > "$T/xdg/autostart/tray.desktop"; printf '[Desktop Entry]\nName=Part\nExec=true\nNoDisplay=true\n' > "$T/xdg/autostart/part.desktop"
printf '[Desktop Entry]\nName=Notes\nExec=sh -c "echo notes >> %s/ran" %%U\nNoDisplay=true\n[Desktop Action x]\nName=X\nExec=false\n' "$T" > "$T/share/applications/notes.desktop"
s list | is '[(a["id"], a["on"]) for a in d["list"]] == [("tray.desktop", False)]' && ok "shows what programs offer, but not parts of other desktops" || no "startup list"
s add notes.desktop | is 'any(a["id"] == "notes.desktop" and a["on"] and a["mine"] for a in d["list"])' && s add ../../x.desktop | is '"error" in d' && ok "adds an app" || no "startup add"
s command 'Say "hi"' "echo \"it's \$HOME\" >> $T/ran" | is 'len(d["list"]) == 3' && ok "adds a command" || no "startup command"
s run | is 'len(d["started"]) == 2'; sleep .5; grep -qx notes "$T/ran" && grep -qx "it's $HOME" "$T/ran" && ok "starts them at login" || { cat "$T/ran" "$XDG_CONFIG_HOME"/autostart/*; no "startup run"; }
s run | is 'd["again"]' && ok "but only once" || no "startup twice"
s off notes.desktop | is '[a["on"] for a in d["list"] if a["id"] == "notes.desktop"] == [False]' && s on notes.desktop | is '[a["on"] for a in d["list"] if a["id"] == "notes.desktop"] == [True]' && s on tray.desktop | is 'all(a["on"] for a in d["list"])' && [ ! -s "$T/none" ] && ok "on and off" || no "startup on off"
s remove notes.desktop | is 'len(d["list"]) == 2' && s remove tray.desktop | is 'len(d["list"]) == 2' && [ -e "$T/share/applications/notes.desktop" ] && ok "off the list, and the app itself stays" || no "startup remove"
printf '#!/bin/sh\necho "$@" >> %s/told\n' "$T" > "$T/tell"; chmod +x "$T/tell"; mkdir -p "$T/tb"; mv "$T/tell" "$T/tb/notify-send"
(export XDG_CONFIG_HOME="$T/sc" XDG_STATE_HOME="$T/ss" XDG_RUNTIME_DIR="$T/sr" PATH="$T/tb:$PATH"; mkdir -p "$T/sc/autostart" "$T/sr"
e() { printf '[Desktop Entry]\nType=Application\nName=%s\nExec=true\n' "$1" > "$XDG_CONFIG_HOME/autostart/$1.desktop"; }
e Old; HYPRLAND_INSTANCE_SIGNATURE=n1 python3 -I "$S/startup.py" run >/dev/null; [ ! -e "$T/told" ] || exit 1; e Sneaky; HYPRLAND_INSTANCE_SIGNATURE=n2 python3 -I "$S/startup.py" run >/dev/null; sleep .3; grep -q Sneaky "$T/told" && ! grep -q Old "$T/told"
rm "$T/told"; HYPRLAND_INSTANCE_SIGNATURE=n3 python3 -I "$S/startup.py" run >/dev/null; sleep .3; [ ! -e "$T/told" ]) && ok "tells when a program put itself on the list" || no "startup news"

echo "== a look inside"
python3 -I - "$S" "$HOME" <<'X' && ok "a preview can not reach your files or the internet" || no "fence"
import os, sys; sys.path.insert(0, sys.argv[1]); sys.dont_write_bytecode = True; import look
if look.FENCE:
    a, b = sys.argv[2] + "/one", sys.argv[2] + "/other"; open(a, "w").write("mine"); open(b, "w").write("secret")
    assert look.shut(a, "cat", look.ORIGINAL)[1] == b"mine"
    assert look.shut(a, "cat", b)[0] and look.shut(a, "sh", "-c", f"echo x > {a}")[0]
    assert look.shut(a, "cat", "/proc/net/dev")[1].count(b":") <= 1; os.unlink(a); os.unlink(b)
X
l() { python3 -I "$S/look.py" "$@"; }; L=$HOME/look; mkdir -p "$L/sub"; printf 'one\ntwo\n' > "$L/2 words.txt"; printf 'x' > "$L/10.txt"; head -c 3000 /dev/urandom > "$L/noise.bin"; : > "$L/empty"; ln -s /nowhere "$L/broken"; touch "$L/.hidden"
(cd "$L" && bsdtar -caf pack.zip "2 words.txt" 10.txt)
l "$L/2 words.txt" | is 'd["kind"] == "text" and d["lines"] == 2 and d["after"].endswith("/10.txt")' && ok "text, and the next file in the order people expect" || no "look text"
l "$L/pack.zip" | is 'd["kind"] == "list" and d["total"] == 2' && l "$L" | is 'd["kind"] == "list" and d["items"][0]["dir"]' && ok "archives and folders" || no "look list"
for f in noise.bin empty broken gone; do l "$L/$f" | is 'd["kind"] == "none"' || no "look $f"; done; ok "says so when there is nothing to show"
if command -v ffmpeg > /dev/null; then ffmpeg -v error -f lavfi -i color=red:s=40x30 -frames:v 1 "$L/a.webp"; l "$L/a.webp" | is 'd["kind"] == "image" and d["file"].endswith(".png")' && ok "pictures Qt can not read itself" || no "look webp"; fi

echo "== printers"
play lpstat <<'X'
#!/bin/bash
[ -e "$W/printer" ] || { echo "lpstat: No destinations added." >&2; exit 1; }
case "$*" in -v) echo "device for Office: ipp://192.168.1.20/ipp/print";; -d) echo "system default destination: Office";; -o) echo "Office-12  ann  2048  Sat 26 Dec 2026 10:00:00";;
"-l -p") printf 'printer Office disabled since Sat 26 Dec 2026 10:00:00 -\n\tPaused\n\tForm mounted:\n\tDescription: Office upstairs\n\tAlerts: media-empty-error\n';; esac
X
for c in lpadmin cupsenable cupsaccept cancel lpoptions lp pacman; do printf '#!/bin/bash\necho "%s $*" >> "$W/log"\n' $c > "$T/bin/$c"; done; chmod +x "$T/bin/"*
printf '#!/bin/bash\n[[ $* != *10.0.0.9* ]] || { echo "lpadmin: Unable to connect to \\"10.0.0.9\\": No route" >&2; exit 1; }\necho "lpadmin $*" >> "$W/log"; touch "$W/printer"\n' > "$T/bin/lpadmin"
p() { python3 -I "$S/printers.py" "$@"; }
p list | is 'd["ready"] and d["printers"] == []' && ok "none yet" || no "printers"
p add "Office!" 10.0.0.9 | is '"No route" in d["error"]' && p add x 'ipp://a b' | is '"address" in d["error"]' && p add x socket://1.2.3.4 | is 'd["driver"]' && ok "says why one can not be added" || no "add wrong"
p add "Office" 192.168.1.20 | is 'd["done"] == "Office"' && grep -q -- "-v ipp://192.168.1.20/ipp/print -m everywhere" "$T/log" && ok "adds one by its number, without a driver" || no "add"
p list | is 'd["printers"][0]["state"] == "paused" and d["printers"][0]["note"] == "Out of paper" and d["printers"][0]["title"] == "Office upstairs" and d["jobs"][0]["id"] == "Office-12"' && ok "tells what is wrong and what waits" || { p list; no "state"; }
p test Office | is 'd["done"]' && p resume Office | is 'd["done"]' && p remove Nobody | is '"error" in d' && ok "test page, start again, remove" || no "printer work"

echo "== network folders"
export ARARYA_SAMBA=$T/samba ARARYA_ROOT=env ARARYA_UID=$(id -u) USER_=$(id -un); f() { python3 -I "$S/folders.py" "$@"; }
play testparm <<< '#!/bin/sh
! grep -q BROKEN "$2"'
play smbpasswd <<< '#!/bin/sh
echo "smbpasswd $*" >> "$W/log"; cat >> "$W/word"'
play smbcontrol <<< '#!/bin/sh
exit 0'
play dolphin <<< '#!/bin/sh
echo "dolphin $*" >> "$W/log"'
mkdir -p "$HOME/Music" "$HOME/.ssh"; printf '[global]\n   hosts allow = 127.0.0.1\n[mine]\n   path = /srv\n' > "$T/samba/smb.conf"; cp "$T/samba/smb.conf" "$T/smb.was"
if getent passwd "$(id -u)" > /dev/null; then
    printf 'pass word\n' | f share "{\"password\":true,\"folders\":[{\"name\":\"Music\",\"path\":\"$HOME/Music\",\"write\":false}]}" | is 'd["done"]' && [ "$(cat "$T/word")" = $'pass word\npass word' ] && f list | is 'd["folders"][0]["name"] == "Music" and not d["folders"][0]["write"] and d["others"][0]["name"] == "mine" and d["password"]' && ok "shares a folder with a password" || no "share"
    [ "$(head -4 "$T/samba/smb.conf")" = "$(cat "$T/smb.was")" ] && grep -q "map to guest\|include = $T/samba/ararya.conf" "$T/samba/smb.conf" && ! grep -q "pass word" -r "$T/samba" && ok "what you wrote yourself stays, and the password is not written down" || no "smb.conf"
    cp "$T/samba/ararya.conf" "$T/before"
    printf 'BROKEN' >> "$T/samba/smb.conf"; f share "{\"folders\":[{\"name\":\"Other\",\"path\":\"$HOME/Music\"}]}" | is '"does not accept" in d["error"]' && cmp -s "$T/before" "$T/samba/ararya.conf" && ok "when Samba says no, everything is as before" || no "undo"
    for x in /etc "$HOME/.ssh" "$HOME/none"; do f share "{\"folders\":[{\"name\":\"x\",\"path\":\"$x\"}]}" | is '"error" in d' || no "shares $x"; done; f share '{"folders":[{"name":"a]\n[b","path":"/tmp"}]}' | is '"error" in d' && ok "never the system, hidden folders or what is not yours" || no "name"
fi
f open '\\PC\my folder' "" | is 'd["done"] == "smb://PC/my%20folder"' || f open '\\PC\my folder' "" | is 'd["done"] == "smb://pc/my%20folder"' && f list | is 'len(d["places"]) == 1' && f open 'smb://ann:secret@nas/x' "" > /dev/null && ! grep -q secret "$XDG_DATA_HOME/user-places.xbel" && ok "opens what Windows calls it, keeps it in the sidebar, but no password" || no "open"
f open 'file:///etc' | is '"error" in d' && for a in $(f list | python3 -Ic 'import json,sys; [print(p["address"]) for p in json.load(sys.stdin)["places"]]'); do f forget "$a" > /dev/null; done; f list | is 'd["places"] == []' && python3 -Ic 'import sys,xml.dom.minidom as m; m.parse(sys.argv[1])' "$XDG_DATA_HOME/user-places.xbel" && ok "and lets go of it" || no "forget"
