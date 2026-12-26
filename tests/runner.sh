#!/usr/bin/env bash
# Ararya Runner with programs made here, and stand-ins for Wine, Proton, the emulator and adb. Nothing is downloaded, nothing reaches the desktop.
set -euo pipefail
S=${SCRIPTS:-$HOME/.config/quickshell/scripts}; T=$(mktemp -d); W=$T/w; F=$T/files; mkdir -p "$W" "$F" "$T/bin" "$T/run" "$T/home"
ok() { echo "ok   $1"; }; no() { echo "FAIL $1"; cat "$T"/run/ararya-runner/* 2>/dev/null | tail -30 || true; exit 1; }
export HOME=$T/home XDG_CONFIG_HOME=$T/home/.config XDG_CACHE_HOME=$T/home/.cache XDG_DATA_HOME=$T/home/.local/share XDG_RUNTIME_DIR=$T/run ARARYA_VMS=$T/home/VMs ARARYA_PACMAN_CONF=$T/pacman.conf W F T ARARYA_ANDROID_REPO=file://$T/repo/ PATH=$T/bin:$PATH; unset ANDROID_HOME ANDROID_SDK_ROOT ANDROID_AVD_HOME WINEPREFIX DISPLAY WAYLAND_DISPLAY
trap 'pkill -f "$T/" 2>/dev/null || true; rm -rf "$T"' EXIT
cat > "$T/make.py" <<'P'
"""a Windows program, a shortcut and an Android app, as small as they get"""
import struct, sys, zipfile
u = lambda s: s.encode("utf-16-le")
def exe(name="", maker="", chip=0x8664, icon=True, text=b""):
    base = 0x1000; res = bytearray(); fix = []
    def text_(k, v): b = struct.pack("<3H", 0, len(v) + 1, 1) + u(k + "\0"); b += b"\0" * (-len(b) % 4) + u(v + "\0"); return b
    ver = u("VS_VERSION_INFO\0") + b"".join(text_(k, v) for k, v in (("CompanyName", maker), ("ProductName", name), ("ProductVersion", "1.2")) if v)
    dib = struct.pack("<IiiHHIIiiII", 40, 16, 32, 1, 32, 0, 0, 0, 0, 0, 0) + b"\x10\x20\xf0\xff" * 256 + bytes(64)
    parts = {3: {1: dib}, 14: {1: struct.pack("<3H", 0, 1, 1) + struct.pack("<4B2HIH", 16, 16, 0, 0, 1, 32, len(dib), 1)}, 16: {1: ver}}
    if not icon: parts = {16: parts[16]}
    def table(rows): return struct.pack("<IIHHHH", 0, 0, 0, 0, 0, len(rows)) + b"".join(struct.pack("<2I", *r) for r in rows)
    n = len(parts); at = 16 + 8 * n; top, rest = [], b""; data = b""; datas = at + n * (24 + 24 + 16)
    for i, (k, v) in enumerate(parts.items()):
        o = at + i * 64; b = v[1]; top.append((k, o | 1 << 31)); rest += table([(1, o + 24 | 1 << 31)]) + table([(1033, o + 48)]) + struct.pack("<4I", base + datas + len(data), len(b), 0, 0); data += b + b"\0" * (-len(b) % 8)
    res = table(top) + rest + data; raw = 0x400
    opt = struct.pack("<H", 0x20b) + bytes(110) + struct.pack("<6I", 0, 0, 0, 0, base, len(res)) + bytes(104)
    head = b"MZ" + bytes(58) + struct.pack("<I", 64) + b"PE\0\0" + struct.pack("<2H3I2H", chip, 1, 0, 0, 0, len(opt), 0) + opt + b".rsrc\0\0\0" + struct.pack("<4I", len(res), base, len(res), raw) + bytes(16)
    return head + bytes(raw - len(head)) + res + text
def lnk(target, args="", folder=""):
    t = target.encode() + b"\0"; info = struct.pack("<7I", 28 + len(t) + 1, 28, 1, 0, 28, 0, 28 + len(t)) + t + b"\0"
    b = b"L\0\0\0" + bytes(16) + struct.pack("<I", 2 | 16 | 32 | 128) + bytes(52) + info
    return b + b"".join(struct.pack("<H", len(x) + 1) + u(x + "\0") for x in (folder, args))
def apk(f, package, label, chips=(), least=24):
    words = ["", "", "package", "manifest", "uses-sdk", "application", package, label]      # the first two stand for attributes with a number
    ids = [0x0101020c, 0x01010001]; body = b"".join(bytes((len(w), len(w.encode()))) + w.encode() + b"\0" for w in words); body += b"\0" * (-len(body) % 4); at, o = [], 0
    for w in words: at.append(o); o += len(w.encode()) + 3
    pool = struct.pack("<2H6I", 1, 28, 28 + 4 * len(words) + len(body), len(words), 0, 256, 28 + 4 * len(words), 0) + struct.pack(f"<{len(words)}I", *at) + body
    none = 0xffffffff; tag = lambda n, a: struct.pack("<2H5I6H", 0x102, 16, 36 + 20 * len(a), 1, none, none, n, 20, 20, len(a), 0, 0, 0) + b"".join(struct.pack("<3IH2BI", none, k, none, 8, 0, t, v) for k, t, v in a)
    x = pool + struct.pack("<2HI2I", 0x180, 8, 16, *ids) + tag(3, [(2, 3, 6)]) + tag(4, [(0, 16, least)]) + tag(5, [(1, 3, 7)])
    with zipfile.ZipFile(f, "w") as z:
        z.writestr("AndroidManifest.xml", struct.pack("<2HI", 3, 8, 8 + len(x)) + x)
        for c in chips: z.writestr(f"lib/{c}/libx.so", b"x")
def dmg(f, name, chip, bad=False):
    """7z looks at what a file is, not at its name, so a zip stands in for a disk"""
    import plistlib
    pic = b"\x89PNG\r\n\x1a\n" + struct.pack(">I4s2I", 13, b"IHDR", 256, 256) + bytes(20); A = f"{name}.app/Contents/"
    with zipfile.ZipFile(f, "w") as z:
        z.writestr("Read me.txt", "hi")
        if chip:
            z.writestr(A + "Info.plist", plistlib.dumps({"CFBundleName": name, "CFBundleExecutable": "../../x" if bad else "main", "CFBundleShortVersionString": "2.0", "CFBundleIconFile": "app"})); z.writestr(A + "MacOS/main", struct.pack("<2I", 0xfeedfacf, chip) + bytes(60)); z.writestr(A + "Resources/app.icns", b"icns" + struct.pack(">I4sI", 16 + len(pic), b"ic08", 8 + len(pic)) + pic)
            l = zipfile.ZipInfo(A + "Resources/out"); l.create_system = 3; l.external_attr = 0o120777 << 16; z.writestr(l, "/etc")
if __name__ == "__main__":
    F = sys.argv[1]; w = lambda n, b: open(f"{F}/{n}", "wb").write(b)
    w("Moon Setup.exe", exe("Moon Notes", "Moon & Sons")); w("calc.exe", exe("Tiny Calc")); w("broken.exe", b"MZ but no"); w("arm.exe", exe("Arm Thing", chip=0xaa64)); w("lacks.exe", exe("Lacks It")); w("pack.msi", b"\xd0\xcf\x11\xe0\xa1\xb1\x1a\xe1" + bytes(99))
    apk(f"{F}/hello.apk", "org.example.hello", "Hello App", ["arm64-v8a"]); apk(f"{F}/old.apk", "org.example.old", "Old App", ["armeabi-v7a"]); dmg(f"{F}/Kite.dmg", "Kite", 0x1000007); dmg(f"{F}/M4.dmg", "M4", 0x100000c); dmg(f"{F}/files.dmg", "", 0); dmg(f"{F}/bad.dmg", "Bad", 0x1000007, True); open(f"{F}/fake.apk", "w").write("hi")
P
cat > "$T/bin/wine" <<'A'
#!/bin/bash
# what Windows would do with the programs above
C=$WINEPREFIX/drive_c; echo "wine $*" >> "$W/said"
case "$*" in
    *"Moon Setup.exe") mkdir -p "$C/Program Files/Moon" "$C/ProgramData/Microsoft/Windows/Start Menu/Moon"; cp "$F/calc.exe" "$C/Program Files/Moon/Moon.exe"; cp "$F/calc.exe" "$C/Program Files/Moon/unins000.exe"
        python3 -c 'import sys; sys.path.insert(0, sys.argv[1]); from make import lnk; M = sys.argv[2] + "/ProgramData/Microsoft/Windows/Start Menu/Moon/"; P = "C:\\program files\\Moon\\"; open(M + "Moon Notes.lnk", "wb").write(lnk(P + "moon.EXE", "--open \"two words\"", P[:-1])); open(M + "Uninstall Moon.lnk", "wb").write(lnk(P + "unins000.exe"))' "$T" "$C"
        printf 'WINE REGISTRY Version 2\n\n[Software\\\\Microsoft\\\\Windows\\\\CurrentVersion\\\\Uninstall\\\\Moon] 1\n"DisplayName"="Moon Notes"\n"UninstallString"="\\"C:\\\\Program Files\\\\Moon\\\\unins000.exe\\" /quiet"\n' > "$WINEPREFIX/system.reg";;
    *unins000.exe*) rm -r "$C/Program Files/Moon";;
    *lacks.exe) [ -e "$W/parts" ] || { echo 'err:module:import_dll Library VCRUNTIME140.dll (which is needed by L"Z:\\lacks.exe") not found' >&2; exit 53; };;
    *calc.exe) sleep 30;;
esac
A
printf '#!/bin/sh\nmkdir -p "$WINEPREFIX/drive_c/Program Files" "$WINEPREFIX/drive_c/windows"; echo boot >> "$W/said"; printf "WINE REGISTRY Version 2\\n" > "$WINEPREFIX/user.reg"\n' > "$T/bin/wineboot"
printf '#!/bin/sh\necho "tricks $*" >> "$W/said"; case "$*" in *dxvk) printf "\\"*d3d11\\"=\\"native\\"\\n" >> "$WINEPREFIX/user.reg";; *vkd3d) printf "\\"*d3d12\\"=\\"native\\"\\n" >> "$WINEPREFIX/user.reg";; *) touch "$W/parts";; esac\n' > "$T/bin/winetricks"; printf '#!/bin/sh\necho "$*" >> "$W/umu"; [ -n "$1" ] || wineboot\n' > "$T/bin/umu-run"
printf '#!/bin/sh\necho "tell $*" >> "$W/said"\n' > "$T/bin/notify-send"; printf '#!/bin/sh\necho "qs $*" >> "$W/said"\n' > "$T/bin/qs"
printf '#!/bin/sh\nshift; mkdir -p "$HOME/trash"; mv "$1" "$HOME/trash/"\n' > "$T/bin/gio"; printf '#!/bin/sh\necho '"'"'[{"focused":true,"scale":1.5}]'"'"'\n' > "$T/bin/hyprctl"
printf '#!/bin/sh\ncase "$1" in -T) cat "$W/lacks" 2>/dev/null;; -S) echo 1000; echo 24;; esac\n' > "$T/bin/pacman"; echo '[multilib]' > "$T/pacman.conf"
printf '#!/bin/sh\nprintf "GPU0:\\n apiVersion = 1.4.1\\n deviceType = PHYSICAL_DEVICE_TYPE_DISCRETE_GPU\\n"\n' > "$T/bin/vulkaninfo"
printf '#!/bin/sh\nexit 0\n' | tee "$T/bin/wineserver" "$T/bin/virsh" > "$T/bin/update-desktop-database"; chmod +x "$T"/bin/*; python3 -I "$T/make.py" "$F"
r() { python3 -I "$S/runner.py" "$@" || true; }; v() { python3 -Ic "import json,sys; d=json.loads(sys.stdin.read().strip().split('\n')[-1]); print(($1))"; }
st() { python3 -Ic "import json,sys; d=json.load(open(sys.argv[1])); print(($2))" "$T/run/ararya-runner/$1.json" 2>/dev/null || true; }
until_() { for _ in $(seq 100); do [ "$(st "$1" 'bool(d["end"])')" = True ] && return; sleep .1; done; no "$1 never ended"; }
P() { r list | v "$1"; }

echo "== what is in a file"
r look "$F/Moon Setup.exe" | v 'd["name"], d["maker"], d["version"], d["chip"], d["setup"], d["layer"], d["icon"][-4:]' | grep -qxF "('Moon Notes', 'Moon & Sons', '1.2', 'x64', True, 'wine', '.png')" && ok "an installer, with name, maker and picture" || no "look"
r look "$F/calc.exe" | v 'd["name"], d["setup"]' | grep -qxF "('Tiny Calc', False)" && ok "a program" || no "program"
r look "$F/broken.exe" | grep -q "broken" && r look "$F/fake.apk" | grep -q "broken" && r look "$T/make.py" | grep -q "This opens" && ok "says when a file is not what it seems" || no "broken"
r look "$F/arm.exe" | grep -q "ARM processor" && r run "$F/arm.exe" | grep -q "ARM processor" && ok "a program for another processor" || no "arm"
r look "$F/hello.apk" | v 'd["name"], d["package"], d["least"], d["chips"], d["api"]' | grep -qxF "('Hello App', 'org.example.hello', 24, ['arm64-v8a'], '34')" && [ "$(r look "$F/old.apk" | v 'd["api"]')" = 30 ] && ok "an Android app, and which Android it needs" || no "apk"

echo "== off until you say yes"
[ "$(P '[w for w, d in d["ways"].items() if d["on"]]')" = "[]" ] && r run "$F/calc.exe" | grep -q "Windows programs are turned off" && r run "$F/hello.apk" | grep -q "Android apps are turned off" && ! grep -q '^wine' "$W/said" 2>/dev/null && ok "nothing opens, nothing is fetched" || no "on by itself"
r look "$F/calc.exe" >/dev/null; r run "$F/calc.exe" '{"layer":"proton"}' | grep -q "Windows games are turned off" && r enable nonsense | grep -q "no such way" && ok "each way by itself" || no "ways"
echo wine-mono > "$W/lacks"; r enable wine | grep -q '"needs": \["wine-mono"' && P 'd["ways"]["wine"]["gets"][0]["size"]' | grep -qx 1024 && P 'd["ways"]["wine"]["on"]' | grep -qx False && ok "names the packages and their size first" || no "needs"
rm "$W/lacks"; r enable wine | grep -q '"id": "way-wine"'; until_ way-wine; grep -q "tricks -q dxvk" "$W/said" && grep -q "tricks -q vkd3d" "$W/said" && [ "$(P '[w for w, d in d["ways"].items() if d["on"]], d["direct"], d["ways"]["wine"]["gets"]')" = "(['wine'], True, [])" ] && ok "Windows programs, with DXVK and VKD3D-Proton" || no "enable wine"
r disable wine | grep -q done && r run "$F/calc.exe" | grep -q "turned off" && r enable wine >/dev/null; until_ way-wine; [ "$(grep -c "tricks -q dxvk" "$W/said")" = 1 ] && ok "off and on again fetches nothing twice" || no "again"

echo "== Windows"
r open "$F/Moon Setup.exe" >/dev/null; grep -qxF "qs ipc call runner open $F/Moon Setup.exe" "$W/said" && ! grep -q '^wine .*Moon' "$W/said" && ok "a new file is shown first, not started" || no "started by itself"
i=$(r run "$F/Moon Setup.exe" | v 'd["id"]'); until_ "$i"; [ "$(st "$i" 'd["step"], d["new"]')" = "('done', ['moon-notes'])" ] && ok "an installer runs, and its program is found" || no "install"
grep -q '"LogPixels"=dword:00000090' "$XDG_DATA_HOME/ararya/runner/wine/user.reg" && ok "drawn at the size of the screen" || no "dpi"
D=$XDG_DATA_HOME/applications/ararya-run-moon-notes.desktop; desktop-file-validate "$D" 2>/dev/null || ! command -v desktop-file-validate >/dev/null || no "menu entry"; grep -qx "Name=Moon Notes" "$D" && [ "$(ls "$XDG_DATA_HOME/applications" | grep -c run)" = 1 ] && ok "in the app menu, without the uninstaller" || no "menu"
r start moon-notes >/dev/null; until_ moon-notes; grep -qF 'Moon/Moon.exe --open two words' "$W/said" && ok "starts from there" || no "start"
r "set" moon-notes '{"menu":false,"name":"Moon\nExec=bad"}' >/dev/null; [ ! -e "$D" ] && r "set" moon-notes '{"menu":true}' >/dev/null && [ "$(grep -c ^Exec "$D")" = 1 ] && ok "a name can not add a command" || no "name"
r "set" moon-notes '{"name":"Moon Notes"}' >/dev/null; r remove moon-notes >/dev/null; until_ moon-notes; [ "$(P 'len(d["programs"])')" = 0 ] && [ ! -e "$D" ] && grep -q 'unins000.exe /quiet' "$W/said" && ok "uninstall uses what the program brought" || no "uninstall"
i=$(r run "$F/calc.exe" | v 'd["id"]'); sleep .8; [ "$(st "$i" 'd["step"]')" = run ] && r run "$F/calc.exe" | grep -q "open already" && r stop "$i" >/dev/null; until_ "$i"; [ "$(st "$i" 'd["words"]')" = Closed ] && ok "a program runs, once, and can be closed" || no "stop"
r open "file://$F/calc.exe" >/dev/null; sleep .6; [ "$(st "$i" 'd["step"]')" = run ] && [ "$(grep -c "qs ipc.*calc" "$W/said")" = 0 ] && ok "the second double click starts it at once" || no "known"; r fresh wine | grep -q "Close its programs" && ok "Windows is not taken away under a program" || no "fresh while running"; r stop "$i" >/dev/null; until_ "$i"
i=$(r run "$F/lacks.exe" | v 'd["id"]'); until_ "$i"; [ "$(st "$i" 'd["step"], d["part"]["verb"]')" = "('failed', 'vcrun2022')" ] && ok "says which part is missing" || no "why"
r parts "$i" "rm -rf" | grep -q "Unknown part" && r parts "$i" vcrun2022 >/dev/null; until_ "$i"; [ "$(st "$i" 'd["step"]')" = done ] && grep -q "tricks -q vcrun2022" "$W/said" && ok "gets it and tries again" || no "parts"
i=$(r run "$F/pack.msi" | v 'd["id"]'); until_ "$i"; grep -q "wine msiexec /i $F/pack.msi" "$W/said" && ok "an .msi" || no "msi"
r enable proton >/dev/null; until_ way-proton; i=$(r run "$F/calc.exe" '{"layer":"proton"}' | v 'd["id"]'); until_ "$i"; grep -qxF "$F/calc.exe" "$W/umu" && ok "Proton, when you choose it" || no "proton"
r remove "$i" >/dev/null; [ -e "$F/calc.exe" ] && ok "taking a program off the list keeps the file" || no "file is gone"
r fresh wine | grep -q done && [ -d "$HOME/trash/wine" ] && ok "a new Windows, the old one is in the trash" || no "fresh"
mv "$T/bin/wine" "$T/w0"; PATH=$T/bin python3 -c pass 2>/dev/null || true; if ! command -v wine >/dev/null; then r run "$F/calc.exe" '{"layer":"wine"}' | grep -q "turned off" && P 'd["ways"]["wine"]["needs"][:1]' | grep -q wine && ok "off when Wine is gone" || no "gone"; fi; mv "$T/w0" "$T/bin/wine"

echo "== macOS"
if command -v 7z >/dev/null; then
    r look "$F/Kite.dmg" | v 'd["name"], d["version"], d["chips"], d["layer"], d["trouble"], d["icon"][-4:]' | grep -qxF "('Kite', '2.0', ['x64'], 'mac', '', '.png')" && ok "a disk image, with name and picture" || no "dmg"
    r look "$F/M4.dmg" | grep -q "Apple chip" && r look "$F/files.dmg" | grep -q "no app in this disk image" && r look "$F/fake.dmg" | grep -q "not there" && ok "says what can not work" || no "dmg trouble"
    [ "$(r look "$F/bad.dmg" | v 'd["run"]')" = Bad ] && ok "a program outside of its app is not believed" || no "path"
    command -v darling >/dev/null || { r run "$F/Kite.dmg" | grep -q "macOS apps are turned off" && ok "asks for Darling first" || no "needs darling"; }
    printf '#!/bin/sh\necho "darling $DPREFIX $*" >> "$W/said"; [ -e "$W/kite" ] || { echo "dyld: Library not loaded: /System/Library/Frameworks/Foo.framework/Versions/A/Foo"; exit 1; }\n' > "$T/bin/darling"; chmod +x "$T/bin/darling"; r run "$F/Kite.dmg" | grep -q "turned off" && r enable mac | grep -q done || no "enable mac"
    i=$(r run "$F/Kite.dmg" | v 'd["id"]'); until_ "$i"; A=$XDG_DATA_HOME/ararya/runner/apps/$i/Kite.app; [ "$(st "$i" 'd["step"], d["new"] == [d["id"]]')" = "('done', True)" ] && [ -x "$A/Contents/MacOS/main" ] && [ ! -L "$A/Contents/Resources/out" ] && [ -e "$XDG_DATA_HOME/applications/ararya-run-$i.desktop" ] && ok "copied out, in the app menu, without links that lead away" || no "install dmg"
    r start "$i" >/dev/null; until_ "$i"; grep -qF "darling $XDG_DATA_HOME/ararya/runner/mac shell /Volumes/SystemRoot$A/Contents/MacOS/main" "$W/said" && [ "$(st "$i" 'd["words"]')" = "It needs Foo, a part of macOS that Darling does not have yet" ] && ok "says why it did not open" || no "darling"
    touch "$W/kite"; r start "$i" >/dev/null; until_ "$i"; [ "$(st "$i" 'd["words"]')" = Closed ] && ok "runs" || no "run dmg"
    r remove "$i" | grep -q done && [ ! -e "$A" ] && [ -d "$HOME/trash/$i" ] && ok "goes to the trash" || no "remove dmg"
else echo "skip  no 7z here"; fi
r picture "$F/Moon Setup.exe" "$T/pic.png" | grep -q done && head -c 4 "$T/pic.png" | grep -q PNG && ok "a picture for Files" || no "picture"

echo "== Android"
r enable android | grep -Eq "terms|virtualization" && [ ! -e "$HOME/Android" ] && ok "nothing is fetched without a yes to the terms" || no "terms"
if [ -w /dev/kvm ]; then
    cat > "$T/bin/adb" <<'A'
#!/bin/bash
echo "adb $*" >> "$W/adb"
case "$*" in *boot_completed) echo 1;; *"install -r"*) echo Success;; *monkey*) echo "Events injected: 1";; *uninstall*) echo Success;; esac
A
    chmod +x "$T/bin/adb"; mkdir -p "$T/repo/sys-img/google_apis_playstore" "$T/z/emulator" "$T/z/platform-tools" "$T/z/x86_64"
    printf '#!/usr/bin/python3 -I\nimport socket, sys, time\na = sys.argv; s = socket.create_server(("127.0.0.1", int(a[a.index("-port") + 1]))); time.sleep(60)\n' > "$T/z/emulator/emulator"; chmod +x "$T/z/emulator/emulator"
    echo "Pkg.Revision=37.3.10" > "$T/z/emulator/source.properties"; echo x > "$T/z/platform-tools/adb"; echo x > "$T/z/x86_64/system.img"
    python3 -I - "$T" <<'P'
import hashlib, os, shutil, sys
T = sys.argv[1]; R = T + "/repo/"; I = "sys-img/google_apis_playstore/"
def pack(folder, to, path):
    shutil.make_archive(T + "/p", "zip", T + "/z", folder); os.replace(T + "/p.zip", R + to); b = open(R + to, "rb").read()
    return f'<remotePackage path="{path}"><revision><major>37</major></revision><channelRef ref="channel-0"/><archives><archive><complete><size>{len(b)}</size><checksum type="sha1">{hashlib.sha1(b).hexdigest()}</checksum><url>{os.path.basename(to)}</url></complete></archive></archives></remotePackage>'
open(R + "repository2-3.xml", "w").write("<r>" + pack("emulator", "emu.zip", "emulator") + pack("platform-tools", "pt.zip", "platform-tools") + "</r>")
open(R + I + "sys-img2-3.xml", "w").write("<r>" + "".join(pack("x86_64", I + f"i{v}.zip", f"system-images;android-{v};google_apis_playstore;x86_64") for v in ("37.2", 36, 34, 30)) + "</r>")
P
    r enable android '{"accept":true,"api":"34"}' >/dev/null; until_ way-android; [ "$(st way-android 'd["step"]')" = done ] && P 'd["ways"]["android"]["on"], d["phones"][0]["api"]' | grep -qxF "(True, 34.0)" && ok "fetches Android once, after that yes" || no "enable android"
    i=$(r run "$F/hello.apk" | v 'd["id"]'); until_ "$i"; [ "$(st "$i" 'd["words"]')" = "Open on Android, and in your app menu" ] && grep -q "install -r $F/hello.apk" "$W/adb" && grep -q "monkey -p org.example.hello" "$W/adb" && ok "installs and opens the app" || no "apk"
    ls "$XDG_DATA_HOME/applications" | grep -q "run-$i" && r start "$i" >/dev/null; until_ "$i"; [ "$(grep -c "install -r" "$W/adb")" = 1 ] && [ "$(grep -c monkey "$W/adb")" = 2 ] && ok "opens again without installing" || no "again"
    r remove "$i" | grep -q done && grep -q "uninstall org.example.hello" "$W/adb" && ok "takes it off Android" || no "remove"
else echo "skip  no virtualization here"; fi
