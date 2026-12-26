#!/usr/bin/env bash
# Android for Ararya Emulator, with a small stand-in for Google's downloads, the emulator and adb. Nothing is downloaded.
set -euo pipefail
S=${SCRIPTS:-$HOME/.config/quickshell/scripts}; T=$(mktemp -d); W=$T/w; mkdir -p "$W" "$T/bin" "$T/run" "$T/home"
ok() { echo "ok   $1"; }; no() { echo "FAIL $1"; exit 1; }
export HOME=$T/home XDG_CACHE_HOME=$T/home/.cache XDG_RUNTIME_DIR=$T/run ARARYA_VMS=$T/home/VMs W ARARYA_ANDROID_REPO=file://$T/repo/ PATH=$T/bin:$PATH; unset ANDROID_HOME ANDROID_SDK_ROOT ANDROID_AVD_HOME
trap 'pkill -f "$T/home/Android" 2>/dev/null || true; rm -rf "$T"' EXIT
printf '#!/bin/sh\nexit 0\n' | tee "$T/bin/notify-send" > "$T/bin/virsh"
cat > "$T/bin/adb" <<'A'
#!/bin/bash
echo "adb $*" >> "$W/adb"
case "$*" in *boot_completed) echo 1;; *"emu kill") kill "$(cat "$W/emu")";; *"install -r"*old.apk) echo "Failure [INSTALL_FAILED_NO_MATCHING_ABIS: x]"; exit 1;; *"install -r"*) echo Success;; esac
A
mkdir -p "$T/repo/sys-img/google_apis_playstore" "$T/z/emulator" "$T/z/platform-tools" "$T/z/x86_64"
cat > "$T/z/emulator/emulator" <<'A'
#!/usr/bin/python3 -I
import os, socket, sys, time
a = sys.argv; open(os.environ["W"] + "/emu", "w").write(str(os.getpid())); open(os.environ["W"] + "/args", "w").write(" ".join(a[1:]))
s = socket.create_server(("127.0.0.1", int(a[a.index("-port") + 1]))); time.sleep(60)
A
chmod +x "$T"/bin/* "$T/z/emulator/emulator"; echo "Pkg.Revision=37.3.10" > "$T/z/emulator/source.properties"; echo x > "$T/z/platform-tools/adb"; head -c 3000000 /dev/urandom > "$T/z/x86_64/system.img"
python3 -I - "$T" <<'P'
import hashlib, os, shutil, sys
T = sys.argv[1]; R = T + "/repo/"; I = "sys-img/google_apis_playstore/"
def pack(folder, to, path, rev, more=""):
    shutil.make_archive(T + "/p", "zip", T + "/z", folder); os.replace(T + "/p.zip", R + to); b = open(R + to, "rb").read()
    return f'<remotePackage path="{path}"><revision><major>{rev}</major></revision><channelRef ref="channel-0"/>{more}<archives><archive><complete><size>{len(b)}</size><checksum type="sha1">{hashlib.sha1(b).hexdigest()}</checksum><url>{os.path.basename(to)}</url></complete></archive></archives></remotePackage>'
open(R + "repository2-3.xml", "w").write("<r>" + pack("emulator", "emu.zip", "emulator", 37) + pack("platform-tools", "pt.zip", "platform-tools", 37) + "</r>")
need = '<dependencies><dependency path="emulator"><min-revision><major>35</major></min-revision></dependency></dependencies>'
open(R + I + "sys-img2-3.xml", "w").write("<r>" + "".join(pack("x86_64", I + f"i{v}.zip", f"system-images;android-{v};google_apis_playstore;x86_64", 7, need) for v in (36, 34, 30)) + "</r>")
P
# their answers are read, also when they say no
d() { python3 -I "$S/android.py" "$@" || true; }; e() { python3 -I "$S/emu.py" "$@" || true; }
m() { e list | python3 -Ic "import json,sys; m=json.load(sys.stdin)['machines'][0]; print($1)"; }
[ "$(d list | python3 -Ic 'import json,sys; d=json.load(sys.stdin); print(len(d["versions"]), any(v["have"] for v in d["versions"]))')" = "3 False" ] && ok "the versions Google has" || no "list"
d get 36 "" | grep -q "accept the terms" && [ ! -e "$HOME/Android" ] && ok "nothing without a yes to the terms" || no "terms"
cp "$T/repo/emu.zip" "$T/good"; printf x | dd of="$T/repo/emu.zip" bs=1 seek=40 conv=notrunc 2>/dev/null
d get 36 accept | grep -q "not what Google says" && [ ! -e "$HOME/Android/Sdk/emulator" ] && ok "a changed file is refused" || no "took a changed file"
cp "$T/good" "$T/repo/emu.zip"; d get 36 accept | tail -1 | grep -q '"done": true' && [ -x "$HOME/Android/Sdk/emulator/emulator" ] && [ -f "$HOME/Android/Sdk/system-images/android-36/google_apis_playstore/x86_64/system.img" ] && ok "download and unpack" || no "get"
[ -z "$(find "$HOME/.cache" "$HOME/Android" -name '*.zip' -o -name '.ararya-*')" ] && ok "nothing is left lying around" || no "leftovers"
e create "My Phone" '{"kind":"android","api":"34"}' | grep -q "Download this version" && ok "a version that is not here says so" || no "made without an image"
e create "My Phone" '{"kind":"android","api":"36","ram":2,"cpus":2,"disk":32}' > /dev/null && grep -q "image.sysdir.1=system-images/android-36/" "$ARARYA_VMS/My Phone/avd/config.ini" && [ -e "$HOME/.android/avd/My_Phone.ini" ] && ok "create" || no "create"
e "set" "My Phone" '{"tablet":true,"cpus":4}' > /dev/null && grep -q "hw.lcd.width=2560" "$ARARYA_VMS/My Phone/avd/config.ini" && ok "a tablet instead" || no "set"
if [ -w /dev/kvm ]; then
    e start "My Phone" | grep -q done || { cat "$XDG_RUNTIME_DIR/ararya-vm/My Phone/log"; no "start"; }
    grep -q -- "-avd My_Phone.* -grpc [0-9]* -grpc-use-token" "$W/args" && ok "start" || no "arguments"
    for _ in $(seq 40); do [ "$(m 'm["booted"]')" = True ] && break; sleep .2; done
    [ "$(m 'm["on"], m["booted"]')" = "True True" ] && m 'm["serial"]' | grep -q '^emulator-55' && ok "adb knows it" || no "never ready"
    e apk "My Phone" /x/new.apk | grep -q done && e apk "My Phone" /x/old.apk | grep -q "another kind of processor" && ok "puts apps on it" || no "apk"
    e trash "My Phone" | grep -q "Shut the machine down" && ok "a running one can not be removed" || no "removed while running"
    e stop "My Phone" | grep -q done; sleep .5; [ "$(m 'm["on"]')" = False ] && ok "stop" || no "stop"
else echo "skip  no virtualization here"; fi
e rename "My Phone" Tab > /dev/null && [ -e "$HOME/.android/avd/Tab.ini" ] && [ ! -e "$HOME/.android/avd/My_Phone.ini" ] && ok "rename" || no "rename"
echo one > "$ARARYA_VMS/Tab/avd/userdata"
if e save Tab | grep -q done; then echo two > "$ARARYA_VMS/Tab/avd/userdata"; e back Tab "$(m 'm["saves"][0]')" > /dev/null; [ "$(cat "$ARARYA_VMS/Tab/avd/userdata")" = one ] && ok "back to a kept state" || no "back"; else [ -z "$(ls "$ARARYA_VMS/Tab/saves")" ] && ok "says when copies cost double"; fi
