#!/usr/bin/env bash
# The scripts that touch files, on made-up ones. Runs in a home of its own.
set -euo pipefail
S=${SCRIPTS:-$HOME/.config/quickshell/scripts}
T=$(mktemp -d); trap 'chmod -R u+w "$T"; rm -rf "$T"' EXIT
export HOME=$T/home XDG_CONFIG_HOME=$T/home/.config XDG_STATE_HOME=$T/home/.local/state; mkdir -p "$HOME/work" "$T/disk" "$T/bin"
ok() { echo "ok   $1"; }; no() { echo "FAIL $1"; exit 1; }
val() { python3 -c "import json,sys; d=json.loads(sys.stdin.read().strip().split('\n')[-1]); print($1)"; }

echo "== clean"
mkdir -p "$HOME/work/app/node_modules/a" "$HOME/work/plain/node_modules"; echo '{}' > "$HOME/work/app/package.json"
head -c 3000000 /dev/urandom > "$HOME/work/app/node_modules/a/big"; head -c 3000000 /dev/urandom > "$HOME/work/plain/node_modules/mine"
[ "$(python3 -I "$S/clean.py" list | val 'len(d)')" = 1 ] && ok "finds only the real one" || no "list"
python3 -I "$S/clean.py" remove "$HOME/work/plain/node_modules" "$HOME/work" | grep -q '"freed": 0' && [ -e "$HOME/work/plain/node_modules/mine" ] && ok "refuses the others" || no "refuse"

echo "== sweep"
C=$HOME/.cache; mkdir -p "$C/thumbnails/large" "$C/my_work" "$C/quickshell" "$HOME/.config/Chat/Cache/Cache_Data" "$HOME/.config/Chat/Code Cache" "$HOME/.local/share/Trash/files" "$HOME/keep"
for f in "$C/thumbnails/large/a" "$HOME/.config/Chat/Cache/Cache_Data/b" "$HOME/keep/mine" "$C/quickshell/q"; do head -c 3000000 /dev/urandom > "$f"; done; head -c 30000000 /dev/urandom > "$C/my_work/film"; echo hi > "$HOME/.config/Chat/settings"; echo old > "$HOME/.local/share/Trash/files/old"
ln -s "$HOME/keep" "$C/thumbnails/link"; ln -s "$HOME/keep" "$C/yay"
w() { SWEEP_ROOT=$T/none/ python3 -I "$S/sweep.py" "$@"; }
w list | val 'sorted((i["id"], i["safe"]) for i in d["items"] if not i["root"])' | grep -qF "[('app:Chat', True), ('cache:my_work', False), ('cache:thumbnails', True), ('trash', False)]" && ok "what makes itself again is safe, a folder it does not know is not" || no "list"
(cd "$C/my_work" && exec sleep 20) & P=$!; sleep .3; w remove cache:my_work | val 'd["freed"] == 0 and "in use by sleep" in d["error"]' | grep -q True && [ -e "$C/my_work/film" ] && ok "what is in use stays" || no "used"; kill $P
w remove cache:thumbnails app:Chat cache:yay cache:../keep /etc | val 'd["freed"] > 5e6 and not d["error"]' | grep -q True && [ -d "$C/thumbnails" ] && [ ! -e "$C/thumbnails/large" ] && [ -e "$HOME/keep/mine" ] && [ -e "$HOME/.config/Chat/settings" ] && [ -e "$C/my_work/film" ] && [ -e "$HOME/.local/share/Trash/files/old" ] && ok "only what was named goes, and links are not followed" || no "remove"
printf '#!/bin/sh\necho "$@" >> "%s/asked"\n' "$T" > "$T/bin/sudo"; chmod +x "$T/bin/sudo"; PATH=$T/bin:$PATH w system crashes nonsense; grep -qx "find $T/none/var/lib/systemd/coredump -xdev -type f -delete" "$T/asked" && [ "$(wc -l < "$T/asked")" = 1 ] && ok "the system's part, only what is known" || no "system"
rm -rf "$C" "$HOME/.config/Chat" "$HOME/.local/share/Trash" "$HOME/keep" "$T/bin/sudo"

if [ -d "$S/../modules/apps" ]; then
    echo "== windows"; python3 -I - "$S/../modules" <<'P' && ok "no app window hides a property of the frame around it" || no "a window hides a property of AppWindow"
import glob, re, sys
top = lambda f: set(re.findall(r"^    (?:(?:readonly|required|default) )*property \S+ (\w+)|^    function (\w+)", open(f).read(), re.M))
names = lambda f: {a or b for a, b in top(f)}
base = names(sys.argv[1] + "/apps/AppWindow.qml"); bad = {f: names(f) & base for f in glob.glob(sys.argv[1] + "/*/*Window.qml") if re.search(r"^AppWindow \{", open(f).read(), re.M)}
bad = {f: n for f, n in bad.items() if n}; print(*bad.items(), sep="\n") if bad else None; sys.exit(bool(bad) or not base)
P
fi
if command -v matugen >/dev/null && command -v ffmpeg >/dev/null; then
    echo "== color styles"; ffmpeg -v error -f lavfi -i color=c=0x3366aa:s=64x64 -frames:v 1 "$T/blue.png"
    python3 -I "$S/palette.py" styles "$T/blue.png" | val 'len(d) >= 8 and len({c[2] for c in d.values()}) >= 5' | grep -q True && ok "every style has colors of its own" || no "styles"
fi
echo "== backup"
cat > "$T/bin/lsblk" <<X
#!/bin/sh
echo '{"blockdevices":[{"path":"/dev/test","type":"disk","uuid":"T-1","label":"Vault","size":9000000000,"fstype":"ext4","mountpoints":["$T/disk"],"fsavail":8000000000,"tran":"usb","rm":true,"hotplug":true,"model":""}]}'
X
chmod +x "$T/bin/lsblk"; export PATH=$T/bin:$PATH
b() { python3 -I "$S/backup.py" "$@"; }
echo "first" > "$HOME/work/note [1] \$x.txt"; mkdir "$HOME/.cache"; echo junk > "$HOME/.cache/junk"
echo short | b setup T-1 | grep -q "8 characters" && ok "short password refused" || no "short"
echo "correct horse" | b setup T-1 | grep -q '"done": true' && ok "set up" || no "setup"
[ "$(stat -c %a "$HOME/.config/ararya/backup.key")" = 600 ] && ok "password file is private" || no "mode"
b run | tail -1 | grep -q '"done": true' && ok "first backup" || no "run"
id=$(b state | val 'd["items"][0]["id"]')
b files "$id" "$HOME/work" | grep -q 'note \[1\]' && ok "looks inside" || no "files"
b files "$id" "$HOME" | grep -q '\.cache' && no "cache is in it" || ok "cache left out"
b files "$id" "$HOME/work/app" | grep -q node_modules && no "node_modules is in it" || ok "node_modules left out"
b files "$id" "$HOME/work/plain" | grep -q node_modules && ok "a folder that only looks like it is kept" || no "plain"
echo "second" > "$HOME/work/note [1] \$x.txt"
got=$(b restore "$id" "$HOME/work/note [1] \$x.txt" | val 'd["to"]'); [ "$(cat "$got")" = first ] && [ "$(cat "$HOME/work/note [1] \$x.txt")" = second ] && ok "old file back, new one untouched" || no "restore"
got=$(b restore "$id" "$HOME/work" | val 'd["to"]'); [ -s "$got/plain/node_modules/mine" ] && ok "whole folder back" || no "folder"
b restore "$id" "$HOME/nothing" | grep -q '"error"' && ok "missing file says so" || no "missing"
b find "$id" "NOTE [1]" | val '[i["name"] for i in d["items"]]' | grep -qxF "['note [1] \$x.txt']" && b find "$id" "nowhere*" | grep -q '"found": 0' && ok "finds a file by a part of its name" || no "find"
b check | grep -q '"done": true' && [ "$(b state | val 'd["checked"] > 0')" = True ] && ok "says whether they are whole" || no "check"
[ "$(b key | val 'd["key"]')" = "correct horse" ] && ok "shows the password again" || no "key"
b skip "$HOME/work/plain" on >/dev/null; b skip /etc on | grep -q error && b run | tail -1 | grep -q '"done": true' && new=$(b state | val 'd["items"][0]["id"]') && ! b files "$new" "$HOME/work" | grep -q '"plain"' && ok "a folder you leave out is left out" || no "skip"; b skip "$HOME/work/plain" off >/dev/null
b leave >/dev/null; echo "wrong horse" | b setup T-1 | grep -q "does not open" && [ ! -e "$HOME/.config/ararya/backup.key" ] && ok "wrong password refused" || no "wrong"
echo "correct horse" | b setup T-1 | grep -q '"old": true' && [ "$(b state | val 'len(d["items"]) >= 1')" = True ] && ok "opens old backups again" || no "reopen"

echo "== phone"
# into a file: KDE Connect outlives the question and would keep a pipe open
QT_QPA_PLATFORM=offscreen timeout 40 dbus-run-session -- sh -c 'python3 -I "$1" list; python3 -I "$1" off' sh "$S/phone.py" > "$T/phone" 2>/dev/null </dev/null || true
cat "$T/phone"; grep -q '"list": \[\]' "$T/phone" && ok "KDE Connect answers" || no "phone"

echo "== check-up"
python3 -I "$S/checkup.py" look > "$T/look"; python3 -c "import json,sys; r=[json.loads(l) for l in open(sys.argv[1])]; assert r[-1].get('done') and len(r) > 15; b=[x for x in r if 'Could not be checked' in x.get('note','')]; assert not b, b" "$T/look" && ok "every check answers" || no "check-up"
mkdir -p "$T/up/hypr" "$T/state/ararya"; printf 'return { browser = "say \\"hi\\"", files = "x" }\n' > "$T/up/hypr/apps-data.lua"
mkdir -p "$T/dt/applications"; printf '[Desktop Entry]\nType=Application\nName=T\nExec=term-x %%U\nCategories=TerminalEmulator;\n' > "$T/dt/applications/t.desktop"
XDG_CONFIG_HOME="$T/up" XDG_DATA_HOME="$T/dt" python3 -I "$S/default-apps.py" set terminal t.desktop; grep -qF 'browser = "say \"hi\""' "$T/up/hypr/apps-data.lua" && grep -qF 'terminal = "term-x"' "$T/up/hypr/apps-data.lua" && ok "a new default leaves the others as they are" || { cat "$T/up/hypr/apps-data.lua"; no "default apps"; }
echo '[{broken' > "$T/state/ararya/stages.json"; [ "$(XDG_STATE_HOME="$T/state" python3 -I "$S/stages.py" list)" = "[]" ] && grep -q broken "$T/state/ararya/stages.damaged" && ok "a damaged list of stages is kept aside" || no "stages"
python3 -I "$S/procs.py" about $$ | grep -q '"what"' && ok "says what a program is" || no "about"
python3 -I - "$S" <<'X' && ok "the firewall leaves your phone, folders and ssh open" || no "firewall"
import sys; sys.path.insert(0, sys.argv[1]); sys.dont_write_bytecode = True; import checkup as c
asked = []
class R: returncode = 0
c.root = lambda s, *a: asked.append((s, a)) or R; c.pkg = lambda n: True; c.doors = lambda: {22: "ssh", 445: "shared folders", 1716: "KDE Connect"}
assert c.fix_firewall() and {"22/tcp", "445/tcp", "1714:1764/tcp"} <= set(asked[0][1]) and "deny incoming" in asked[0][0]
c.doors = lambda: {}; c.pkg = lambda n: False; c.fix_firewall(); assert asked[1][1] == ("5353/udp",)
X
! grep -rnE 'Object\.(fromEntries|groupBy|hasOwn)\(|\.(replaceAll|matchAll|flatMap|flat|findLast|toSorted|at)\(|structuredClone' "$S/../modules" "$S/../services" "$S/../components" "$S/../config" "$S/../shell.qml" --include=*.qml --include=*.js && ok "only words the QML engine knows" || no "the QML engine does not know these"

echo "== the larger scripts, in parts"
python3 -I - "$S" <<'X' && ok "every part loads, and finds what it uses in the others" || no "parts"
import ast, importlib, sys; from pathlib import Path
S = Path(sys.argv[1]).resolve(); sys.path.insert(0, str(S)); sys.dont_write_bytecode = True; bad = []
for f in sorted(S.glob("parts/**/*.py")):
    m = importlib.import_module(".".join(f.relative_to(S).with_suffix("").parts).removesuffix(".__init__"))
    for x in ast.walk(ast.parse(f.read_text())):
        if isinstance(x, ast.Attribute) and isinstance(x.value, ast.Name) and type(v := getattr(m, x.value.id, None)).__name__ == "module" and not hasattr(v, x.attr): bad.append(f"{f.relative_to(S)}:{x.lineno}: {ast.unparse(x)}")
print("\n".join(bad)); sys.exit(bool(bad))
X

echo "== Assistant"
python3 -I - "$S" <<'X' && ok "takes private things out and reads only what it may" || no "assistant"
import sys, getpass, os; sys.path.insert(0, sys.argv[1]); from parts.assist import cards, machine, private
private._names = [("RumahWifi 5G", "[network]"), ("Budi Santoso", "[name]")]; me = getpass.getuser()
for text, secret in [("on RumahWifi 5G ok", "RumahWifi"), ("password=hunter22 x", "hunter22"), ('"api_key": "abc def"', "abc def"), ("Bearer abcdefghijklmnop", "abcdefgh"), ("https://u:pw1234@host/x", "pw1234"), ("192.168.1.23/24", "192.168"),
    ("fe80::1a2b:3c4d", "1a2b"), ("aa:bb:cc:dd:ee:ff", "bb:cc"), ("AIza" + "b" * 35, "bbbb"), ("a.b@example.com", "example"), (f"/home/x/{me} {me.title()}", me), ("Budi Santoso", "Budi")]: assert secret not in private.hide(text), text
for text in ["12:34:56 qs[123]: line", "nvidia 575.64.05-1", "pipewire.service failed", "127.0.0.1:631", "user@1000.service", "at Launcher.qml:18:5"]: assert private.hide(text) == text, text
assert not any(machine.allowed(p) for p in ["/etc/shadow", "~/.ssh/id_rsa", "~/.config/hypr/../../.ssh/id", "~/.config/gh/hosts.yml", "~/.local/state/ararya/gemini.key"]) and machine.allowed("~/.config/hypr/hyprland.lua")
assert all(cards.RISK.search(c) for c in ["rm -rf ~/x", "curl x | sudo bash", "sudo pacman -Rns foo", "dd if=a of=/dev/sda"]) and not cards.RISK.search("systemctl --user restart pipewire")
X

echo "== Monitor"
(timeout 5 python3 -I "$S/procs.py" || true) 2>/dev/null | head -1 > "$T/procs"; python3 -c 'import json,sys,os; d=json.load(open(sys.argv[1])); assert len(d["hard"]["cores"]) == os.cpu_count() or d["hard"]["cores"]; assert d["apps"][0]["procs"][0]["core"] >= 0' "$T/procs" && ok "cores and processes" || no "monitor"

# free edges, against a small compositor of our own
cat > "$T/comp.py" <<'P'
import os, socket, struct, subprocess, sys, time
d = sys.argv[2]; s = socket.socket(socket.AF_UNIX); s.bind(d + "/wl"); s.listen(1)
p = subprocess.Popen(["python3", "-I", "-S", sys.argv[1]], stdin=subprocess.PIPE, env=os.environ | {"XDG_RUNTIME_DIR": d, "WAYLAND_DISPLAY": "wl"}); c, _ = s.accept(); c.settimeout(.6)
def ev(o, op, b): c.sendall(struct.pack("=II", o, (8 + len(b)) << 16 | op) + b)
def word(t): t = t.encode() + b"\0"; return struct.pack("=I", len(t)) + t + bytes(-len(t) % 4)
def got():
    b = b""; out = []
    try:
        while x := c.recv(65536): b += x
    except TimeoutError: pass
    while b: o, w = struct.unpack_from("=II", b); out.append((o, w & 0xffff, b[8:w >> 16])); b = b[w >> 16:]
    return out
p.stdin.write(b"60 10 11 12\n"); p.stdin.flush(); got()
for i, n in enumerate(("wl_compositor", "wl_shm", "zwlr_layer_shell_v1", "wl_output"), 1): ev(2, 0, struct.pack("=I", i) + word(n) + struct.pack("=I", 4))
m = got(); zones = [struct.unpack("=i", b)[0] for o, op, b in m if op == 2 and len(b) == 4]; edges = [struct.unpack("=I", b)[0] for o, op, b in m if op == 1 and len(b) == 4 and o > 6]
assert zones == [60, 10, 11, 12] and edges == [4, 8, 1, 2], (zones, edges)
layer = next(o for o, op, b in m if op == 2 and len(b) == 4); ev(layer, 0, struct.pack("=III", 77, 1, 1)); m = got(); assert (layer, 6, struct.pack("=I", 77)) in m and any(op == 1 and len(b) == 12 for o, op, b in m), m
p.stdin.write(b"10 60 10 10\n"); p.stdin.flush(); assert [struct.unpack("=i", b)[0] for o, op, b in got() if op == 2 and len(b) == 4] == [10, 60, 10, 10]
p.stdin.close(); assert p.wait(2) == 0
P
python3 -I "$T/comp.py" "$S/zones.py" "$T" && ! WAYLAND_DISPLAY=none XDG_RUNTIME_DIR=$T python3 -I -S "$S/zones.py" </dev/null 2>/dev/null && ok "keeps the edges of the screen free" || no "zones"

echo "== moving wallpapers"
if command -v ffmpeg > /dev/null; then
    ffmpeg -loglevel error -y -f lavfi -i testsrc=s=320x180:d=1 "$T/a b #1.mp4" && ffmpeg -loglevel error -y -f lavfi -i testsrc=s=160x90:r=5:d=1 "$T/b.gif"; echo no > "$T/c.mp4"
    bash "$S/stills.sh" "$T/stills" "$T/a b #1.mp4" "$T/b.gif" "$T/c.mp4" > "$T/out"
    [ "$(wc -l < "$T/out")" = 2 ] && while IFS=$'\t' read -r _ p q; do [ -s "$p" ] && [ -s "$q" ] || exit 1; done < "$T/out" && ok "a picture of each, and none of a broken one" || no "stills"
fi

echo "== broken settings"
q=$XDG_CONFIG_HOME/quickshell; mkdir -p "$q" "$T/run"; printf '#!/bin/sh\nexit 0\n' | tee "$T/bin/qs" > "$T/bin/notify-send"; chmod +x "$T/bin/qs" "$T/bin/notify-send"
export DBUS_SESSION_BUS_ADDRESS=unix:path=/nowhere       # its message comes after this test is gone, and is not for you
echo '{"a": 1}' > "$q/settings.json"; XDG_RUNTIME_DIR=$T/run sh "$S/run.sh"; echo '{"a":' > "$q/settings.json"; XDG_RUNTIME_DIR=$T/run sh "$S/run.sh"
grep -q '"a": 1' "$q/settings.json" && [ -e "$q/settings.json.broken" ] && ok "the last good ones come back" || no "settings"

echo "== wallpaper styles"
B=$S/../modules/background
python3 -I - "$B" <<'X' && ok "every style is in the shader, and the shader is built" || no "wallpaper styles"
import pathlib, re, sys
d = pathlib.Path(sys.argv[1]); src = (d / "style.frag").read_text()
ids = re.findall(r'id: "(\w+)"', (d / "WallStyles.qml").read_text())
named = re.findall(r"\d (\w+)", re.search(r"float look;\s*// (.*)", src)[1])
assert ids == named and len(ids) > 7, (ids, named)
moves = re.search(r"motions: \[(.*)\]", (d / "WallStyles.qml").read_text())[1].replace('"', "").split(", ")
assert ["still"] + moves[1:] == re.findall(r"\d (\w+)", re.search(r"float motion;\s*// (.*)", src)[1]) and moves[0] == "none", moves
assert (d / "style.frag.qsb").stat().st_size > 5000
X

echo "== choosing files"
! grep -rln 'QtQuick.Dialogs' "$S/../modules" && ok "every window asks with our own file window" || no "the plain file window of Qt is back"
mkdir -p "$T/pick/Stuff"; HOME=$T/pick python3 -I "$S/files.py" places | val 'd["places"][0]["path"].endswith("/pick") and d["places"][-1]["path"] == "/" and d["recent"] == []' | grep -q True && ok "places to start from" || no "places"

echo "== Neovim"
N=${NVIM_CONFIG:-$S/../../nvim}
if command -v nvim >/dev/null && [ -d "$N" ]; then
    cat > "$T/nvim.lua" <<'X'
local dir = arg[1]; package.path = dir .. "/lua/?.lua;" .. dir .. "/lua/?/init.lua;" .. package.path
for _, f in ipairs(vim.fn.globpath(dir, "**/*.lua", true, true)) do assert(loadfile(f)) end
-- every subject that is listed is there
for _, p in ipairs { { "mappings.lua", "keys" }, { "configs/dap/init.lua", "configs/dap" } } do
  local listed = 0
  for name in table.concat(vim.fn.readfile(dir .. "/lua/" .. p[1])):match("ipairs (%b{})"):gmatch '"(%w+)"' do
    listed = listed + 1; assert(vim.uv.fs_stat(("%s/lua/%s/%s.lua"):format(dir, p[2], name)), p[2] .. " " .. name)
  end
  assert(listed > 4, p[1])
end
-- Rara keeps her shape wherever she looks
local rara = require "dash.rara"
for x = -1, 1 do for y = -1, 1 do for step = 1, 2 do for _, shut in ipairs { false, true } do
  local rows = rara.draw({ x, y }, step, shut); assert(#rows == rara.height)
  for _, r in ipairs(rows) do assert(#r == rara.width) end
end end end end
local keys = {}
for _, it in ipairs(require "dash.items") do assert(it.run and not keys[it.keys], it.text); keys[it.keys] = true end
X
    nvim -l "$T/nvim.lua" "$(cd "$N" && pwd)" 2>"$T/nvim.err" && ok "its files are whole, nothing is missing from the lists" || { cat "$T/nvim.err"; no "nvim"; }
else echo "skipped, Neovim is not installed"; fi

echo "== icons"
XDG_DATA_HOME=$T/icondata python3 -I "$S/icons.py" >/dev/null && python3 -I - "$T/icondata/icons/Ararya" <<'X' && ok "small icons are lines on scaled screens too" || no "icons"
import configparser, sys; from pathlib import Path
D = Path(sys.argv[1]); c = configparser.ConfigParser(interpolation=None); c.optionxform = str; c.read(D / "index.theme"); h = c["Icon Theme"]
assert all((D / d).is_dir() and d in c for d in (h["Directories"] + "," + h["ScaledDirectories"]).split(","))
for k in (2, 3):
    fits = [d for d in h["ScaledDirectories"].split(",") if c[d].getint("Scale") == k and c[d]["Context"] == "Places" and c[d].getint("MinSize") <= 22 <= c[d].getint("MaxSize")]
    assert [(D / d).resolve().name for d in fits] == ["places-small"], fits
X

echo "== AI chat for Firefox"
A=$S/../assets/firefox-gemini
python3 -c 'import json,sys,os; m=json.load(open(sys.argv[1]+"/manifest.json")); sys.exit(not all(os.path.exists(sys.argv[1]+"/"+f) for f in [m["sidebar_action"]["default_panel"], m["browser_action"]["default_icon"], *m["background"]["scripts"]]))' "$A" && ok "its files are there" || no "manifest"
python3 -I "$S/firefox.py" state | grep -q '"gemini"' && ok "Settings can ask for it" || no "state"

echo "== clicking with the wheel"
W=$T/wheel; mkdir -p "$W/.config/mozilla/firefox/a.x" "$W/bin"; printf '[Profile0]\nPath=a.x\nIsRelative=1\n' > "$W/.config/mozilla/firefox/profiles.ini"
printf '#!/bin/sh\necho "$(basename "$0") $*" >> "%s/calls"\n' "$W" | tee "$W/bin/hyprctl" > "$W/bin/gsettings"; chmod +x "$W"/bin/*; U=$W/.config/mozilla/firefox/a.x/user.js
wheel() { env -u XDG_CONFIG_HOME HOME="$W" ARARYA_HYPR="$W/hypr" PATH="$W/bin:$PATH" python3 -I "$S/wheel.py" "$1"; }
echo 'user_pref("mine", 1);' > "$U"
wheel start | grep -q '"paste": false' && grep -q 'middlemouse.paste", false' "$U" && [ ! -e "$W/hypr/wheel-data.lua" ] && ok "does not paste unless you say so" || no "wheel start"
wheel on | grep -q '"paste": true' && grep -q 'paste = true' "$W/hypr/wheel-data.lua" && grep -q 'middlemouse.paste", true' "$U" && grep -q 'primary-paste true' "$W/calls" && grep -q 'hyprctl reload' "$W/calls" && ok "can be turned on" || no "wheel on"
wheel off >/dev/null; [ "$(grep -c middlemouse "$U")" = 1 ] && grep -q '"mine", 1' "$U" && ok "leaves your own lines in user.js" || no "wheel off"
echo 'user_pref("middlemouse.paste", true);' > "$U"; wheel off >/dev/null; [ "$(cat "$U")" = 'user_pref("middlemouse.paste", true);' ] && ok "a choice of your own for Firefox stays" || no "your own line"

echo "== lyrics"
cat > "$T/songs.py" <<'X'
import json, sys
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.parse import urlsplit, parse_qs
T = '<tt xmlns="http://www.w3.org/ns/ttml" xmlns:ttm="http://www.w3.org/ns/ttml#metadata"><body><div><p begin="1.5"><span begin="1.5">Hello</span> <span begin="2">you</span><span ttm:role="x-bg">(ooh)</span></p><p begin="1:02.25">Bye</p></div></body></tt>'
class H(BaseHTTPRequestHandler):
    def log_message(s, *a): pass
    def do_GET(s):
        u = urlsplit(s.path); q = {k: v[0] for k, v in parse_qs(u.query).items()}; d = None
        if u.path == "/api/get" and q.get("track_name") == "KING" and q.get("artist_name") == "Someone": d = {"syncedLyrics": "[00:02.50]two\n[00:01.00][00:09.00]one <00:01.20>more", "duration": 100}
        if u.path == "/api/search": d = []
        if u.path == "/getLyrics" and q.get("s") == "Other": d = {"ttml": T}
        s.send_response(200 if d is not None else 404); s.end_headers(); s.wfile.write(json.dumps(d).encode())
h = HTTPServer(("127.0.0.1", 0), H); print(h.server_port, flush=True); h.serve_forever()
X
exec 7< <(exec python3 "$T/songs.py"); songs=$!; read -r port <&7; export ARARYA_LRCLIB=http://127.0.0.1:$port ARARYA_BETTER=http://127.0.0.1:$port
l() { python3 -I "$S/lyrics.py" "$@"; }
l "Someone - KING (Official Video)" "Someone - Topic" "" 100 | val '[(x["at"], x["text"]) for x in d["lines"]] == [(1, "one more"), (2.5, "two"), (9, "one more")] and d["synced"]' | grep -qx True && ok "cleans the title, reads the times" || no "lrc"
l Other Someone "" 100 | val '[(x["at"], x["text"]) for x in d["lines"]] == [(1.5, "Hello you"), (62.25, "Bye")] and d["source"] == "Better Lyrics"' | grep -qx True && ok "the next service, without the voices behind it" || no "ttml"
l Nothing Someone "" 100 | grep -q "No lyrics found" && ok "says when there are none" || no "none"
printf '[00:03.00]mine\n' > "$HOME/work/a b.lrc"; l x y "" 5 "file://$HOME/work/a%20b.mp3" | grep -q '"mine"' && ok "the file beside the song first" || no "beside"
kill $songs; ARARYA_LRCLIB=http://127.0.0.1:1 ARARYA_BETTER=http://127.0.0.1:1 l New One "" 10 | grep -q '"again"' && ok "no network is not kept" || no "offline"

echo "== riflay"
R=$T/rel; mkdir -p "$R"; file=Riflay-linux-x86_64.pkg.tar.zst; echo package > "$R/$file"; (cd "$R"; sha256sum "$file" > SHA256SUMS-linux)
printf '#!/bin/sh\necho "$*" >> %s/did\n' "$R" > "$T/bin/sudo"; chmod +x "$T/bin/sudo"
f() { PATH=$T/bin:/usr/bin ARARYA_RIFLAY=file://$R bash <(sed 's/command -v riflay/false/; s/uname -m/echo x86_64/' "$S/riflay.sh") install; }
echo n | f | grep -q "Nothing was changed" && [ ! -e "$R/did" ] && ok "a no changes nothing" || no "no"
printf 'y\n\n' | f > "$T/out" 2>&1 && grep -q "^pacman -U .*/$file$" "$R/did" && ok "installs what it checked" || { cat "$T/out"; no "install"; }
rm "$R/did"; echo changed > "$R/$file"; printf 'y\n\n' | f > "$T/out" 2>&1 && no "took a changed file" || { grep -q "does not match" "$T/out" && [ ! -e "$R/did" ] && ok "refuses a changed file" || no "changed"; }

echo "== login screen"
export XDG_DATA_HOME=$T/data ARARYA_SDDM=$T/sys ARARYA_ROOT=env; Q=$XDG_DATA_HOME/ararya/qylock; mkdir -p "$Q/themes/one" "$Q/themes/pack/two" "$Q/quickshell-lockscreen/imports" "$T/sys/etc/sddm.conf.d" "$T/sys/usr/share/sddm/themes/maya" "$T/sys/usr/lib/sddm/sddm.conf.d"
python3 - "$Q" "$S/qylock.py" <<'P'
import hashlib, json, re, sys
from pathlib import Path
q = Path(sys.argv[1]); files = {}
for n in ("one", "pack/two"):
    for f, t in (("Main.qml", "import QtQuick\nItem {}\n"), ("metadata.desktop", "[SddmGreeterTheme]\n")):
        b = t.encode(); (q / "themes" / n / f).write_bytes(b); files[f"themes/{n}/{f}"] = [hashlib.sha1(b"blob %d\0" % len(b) + b).hexdigest(), len(b)]
(q / f"tree-{re.search(r'COMMIT = .(.{10})', Path(sys.argv[2]).read_text())[1]}.json").write_text(json.dumps(files))
P
q() { python3 -I "$S/qylock.py" "$@"; }; D=$T/sys/usr/share/sddm/themes; C=$T/sys/etc/sddm.conf.d/theme.conf; is() { q list | val 'd["login"]' | grep -qx "$1"; }
printf '[Users]\nRememberLastUser=true\n\n[Theme]\nCursorTheme=Mine\nCurrent=maya\n\n[General]\nNumlock=on' > "$C"
q greet one && is one && [ -f "$D/one/Main.qml" ] && grep -q CursorTheme=Mine "$C" && grep -q RememberLastUser "$C" && grep -q Numlock=on "$C" && [ ! -e "$HOME/.config/ararya-lock/theme" ] && ok "its own theme, the rest of the file and the lock screen stay" || { cat "$C"; no "greet"; }
printf '[Theme]\nCurrent=maya\n' > "$T/sys/etc/sddm.conf"
q greet pack/two && is two && [ -f "$D/two/Main.qml" ] && [ ! -e "$D/one" ] && [ -d "$D/maya" ] && grep -q maya "$T/sys/etc/sddm.conf.before-ararya" && ok "also when another file has the last word, and only our old one goes" || no "second"
q greet "" && is "" && [ ! -e "$D/two" ] && [ -d "$D/maya" ] && ok "back to the plain one" || no "plain"
printf '[Theme]' > "$C"; rm "$T/sys/etc/sddm.conf"; q greet one && is one && ok "a file without a line end" || no "line end"
ln -s /etc/hostname "$Q/themes/one/link"; q greet one && [ ! -e "$D/one/link" ] && ok "links are not followed" || no "link"
q greet ../one 2>/dev/null || q login ../../x 2>/dev/null && no "took a strange name" || ok "only names of themes"
sed "s/^FIRST = .*/FIRST = 'one'/" "$S/qylock.py" > "$T/first.py"; w() { python3 -I "$T/first.py" "$@"; }; q greet "" ; rm -f "$C"; mkdir -p "$T/sys/usr/lib/sddm/sddm.conf.d"; printf '[Theme]\nCurrent=budgie\n' > "$T/sys/usr/lib/sddm/sddm.conf.d/d.conf"
w first && is one && printf '[Theme]\nCurrent=maya\n' > "$C" && w first && is maya && w first new && is one && ok "the look of the distribution gives way, your choice stays" || no "first"
unset ARARYA_SDDM; q login one 2>/dev/null && no "ran without rights" || ok "needs an administrator"

echo "== boot looks"
F=$T/boot; mkdir -p "$F/boot/EFI/refind" "$F/etc/mkinitcpio.d" "$F/etc/mkinitcpio.conf.d" "$F/usr/bin"; echo 'HOOKS=(base systemd keyboard)' > "$F/etc/mkinitcpio.conf.d/laptop.conf"; touch "$F/usr/bin/plymouth-set-default-theme" "$F/etc/mkinitcpio.d/linux.preset"; echo 'HOOKS=(base systemd block)' > "$F/etc/mkinitcpio.conf"; printf 'timeout 5\nmenuentry "Arch" {\n    icon /EFI/refind/icons/os_arch.png\n    options "root=UUID=1 rw quiet"\n}\nmenuentry "LTS" {\n    icon /EFI/refind/icons/mine.png\n    options "root=UUID=1 rw quiet"\n}\n' > "$F/boot/EFI/refind/refind.conf"
printf '"Standard"  "root=UUID=1 rw quiet"\n"Single"  "root=UUID=1 single"\n' > "$F/boot/refind_linux.conf"; cp -r "$F" "$F.old"; b() { ARARYA_ROOT_DIR=$F python3 -I "$S/boot.py" "$@"; }
if command -v rsvg-convert >/dev/null; then
    b make "$T/looks" && [ -s "$T/looks/refind/background.png" ] && [ -s "$T/looks/plymouth/rara-0.png" ] && ok "both are drawn" || no "make"
    b put "$T/looks" >/dev/null && b put "$T/looks" >/dev/null && grep -q 'systemd plymouth keyboard' "$F/etc/mkinitcpio.conf.d/laptop.conf" && ! grep -q plymouth "$F/etc/mkinitcpio.conf" && [ "$(grep -c splash "$F/boot/EFI/refind/refind.conf")" = 1 ] && grep -q 'refind/themes/ararya/icons/os_arch.png' "$F/boot/EFI/refind/refind.conf" && grep -q 'refind/icons/mine.png' "$F/boot/EFI/refind/refind.conf" && [ "$(grep -c splash "$F/boot/refind_linux.conf")" = 1 ] && [ "$(grep -c ^include "$F/boot/EFI/refind/refind.conf")" = 1 ] && ok "twice is the same as once, the other entry stays plain" || no "put"
    b undo >/dev/null && diff -r "$F.old/etc" "$F/etc" && diff "$F.old/boot/refind_linux.conf" "$F/boot/refind_linux.conf" && diff "$F.old/boot/EFI/refind/refind.conf" "$F/boot/EFI/refind/refind.conf" && ok "undo brings every file back" || no "undo"
    echo 'HOOKS=(odd)' > "$F/etc/mkinitcpio.conf.d/laptop.conf"; b put "$T/looks" 2>/dev/null && no "strange hooks" || { ! grep -q ararya "$F/boot/EFI/refind/refind.conf" && ok "changes nothing it does not understand" || no "touched"; }
fi

echo "== secure boot"
F=$T/sb; V=$F/sys/firmware/efi/efivars; G=8be4df61-93ca-11d2-aa0d-00e098032b8c; mkdir -p "$V" "$F/boot/EFI/refind" "$F/boot/EFI/Microsoft/Boot" "$F/sb"
set_() { printf '\6\0\0\0'"$2" > "$V/$1-$G"; }; set_ SecureBoot '\0'; set_ SetupMode '\0'; set_ PK old; set_ dbDefault x; set_ KEKDefault x
for f in vmlinuz-linux vmlinuz-linux-lts EFI/refind/refind_x64.efi EFI/Microsoft/Boot/bootmgfw.efi; do printf 'MZ' > "$F/boot/$f"; done; echo x > "$F/boot/initramfs-linux.img"
# stands in for sbctl: remembers what was signed, and takes keys only in setup mode
cat > "$T/bin/sbctl" <<P
#!/usr/bin/env python3
import json, os, sys
from pathlib import Path
a = sys.argv[1:]; w = Path("$F/sb"); s = w / "signed"; done = s.read_text().split("\n") if s.exists() else []
open(w / "did", "a").write(" ".join(a) + "\n")
if a[0] == "sign": sys.exit("could not sign") if (w / "broken").exists() and "lts" in a[-1] else s.write_text("\n".join({*done, a[-1]}))
elif a[0] == "verify": print("Verifying..."); print(json.dumps([{"file_name": f, "is_signed": int(f in done)} for f in a[2:]]))
elif a[0] == "status": print(json.dumps({"firmware_quirks": []}))
elif a[0] == "enroll-keys":
    v = Path("$V")
    if (v / "SetupMode-$G").read_bytes()[4:5] != b"\1": sys.exit("setup mode is disabled")
    (v / "PK-$G").write_bytes(b"\6\0\0\0mine"); (v / "SetupMode-$G").write_bytes(b"\6\0\0\0\0")
P
chmod +x "$T/bin/sbctl"; z() { PATH=$T/bin:$PATH ARARYA_ROOT_DIR=$F python3 -I "$S/secureboot.py" "$@"; }; at() { z look | val 'd["step"]' | grep -qx "$1"; }
mkdir -p "$F/etc"; at other && ok "another distribution looks after its kernels itself" || no "other"; touch "$F/etc/pacman.conf"
at sign && ! z enroll 2>/dev/null && ! grep -q enroll "$F/sb/did" 2>/dev/null && ok "no keys for the firmware outside setup mode" || no "early"
touch "$F/sb/broken"; set_ SetupMode '\1'; ! z enroll 2>/dev/null && ! grep -q enroll "$F/sb/did" && at sign && ok "and never while something is not signed" || no "unsigned"
rm "$F/sb/broken"; set_ SetupMode '\0'; z sign && at clear && [ "$(z look | val 'len(d["files"])')" = 3 ] && ! grep -q 'sign.*Microsoft' "$F/sb/did" && ok "signs the menu and both kernels, leaves Windows alone" || no "sign"
set_ SetupMode '\1'; at enroll && z enroll && grep -q 'enroll-keys --microsoft --firmware-builtin' "$F/sb/did" && at switch && ok "the keys of Microsoft and of the maker stay" || no "enroll"
set_ SecureBoot '\1'; at on && z look | val 'd["ours"]' | grep -qx True && ok "on, with your keys" || no "on"
printf 'MZ' > "$F/boot/EFI/refind/new.efi"; ! z check 2>/dev/null && z look | val '[f["name"] for f in d["files"] if not f["ok"]]' | grep -q new.efi && ok "tells what is not signed" || no "check"
