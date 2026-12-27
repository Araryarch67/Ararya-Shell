#!/usr/bin/env bash
# Ararya Game and the mouse cursor, on a made-up Steam and a made-up server. Runs in a home of its own.
set -euo pipefail
S=${SCRIPTS:-$HOME/.config/quickshell/scripts}
T=$(mktemp -d); trap 'kill ${web:-} 2>/dev/null || true; rm -rf "$T"' EXIT
export HOME=$T/home; export XDG_CONFIG_HOME=$HOME/.config XDG_CACHE_HOME=$HOME/.cache XDG_DATA_HOME=$HOME/.local/share ARARYA_HYPR=$HOME/.config/hypr
mkdir -p "$T/bin" "$T/web"; export PATH=$T/bin:$PATH
ok() { echo "ok   $1"; }; no() { echo "FAIL $1"; exit 1; }
val() { python3 -c "import json,sys; d=json.loads(sys.stdin.read().strip().split('\n')[-1]); print(($1))"; }
# nothing here may reach the real desktop
printf '#!/bin/sh\n[ "$1" = monitors ] && echo '"'"'[{"focused":true,"scale":1.6}]'"'"'\necho "$@" >> %s/said\n' "$T" > "$T/bin/hyprctl"
printf '#!/bin/sh\n[ "$1" = get ] && echo "'"'"'default'"'"'"\necho "$@" >> %s/said\n' "$T" > "$T/bin/gsettings"
printf '#!/bin/sh\necho "steam $@" >> %s/said\n' "$T" > "$T/bin/steam"; cp "$T/bin/steam" "$T/bin/systemd-run"
printf '#!/bin/sh\nshift; mkdir -p "$HOME/trash"; mv "$1" "$HOME/trash/"\n' > "$T/bin/gio"; chmod +x "$T"/bin/*

F=$HOME/.local/share/Steam; mkdir -p "$F"/{config,userdata/1/config,steamapps/compatdata/100/pfx}
python3 - "$F" <<'X'
import sys; from pathlib import Path; F = Path(sys.argv[1])
tree = lambda *k, inside="": "".join("\t" * i + f'"{n}"\n' + "\t" * i + "{\n" for i, n in enumerate(k)) + inside + "".join("\t" * i + "}\n" for i in reversed(range(len(k))))
(F / "config/config.vdf").write_text(tree("InstallConfigStore", "Software", "Valve", "Steam", inside='\t\t\t\t"Token"\t\t"a \\"secret\\" \\\\ C:\\\\x\ntwo lines"\n'))
(F / "config/config.vdf").chmod(0o600)
(F / "config/loginusers.vdf").write_text(tree("users", "76561197960265729", inside='\t\t"MostRecent"\t\t"1"\n'))
(F / "userdata/1/config/localconfig.vdf").write_text(tree("UserLocalConfigStore", "Software", "Valve", "Steam", "apps", "100", inside='\t\t\t\t\t\t"LaunchOptions"\t\t"A=\\"x y\\" %command%"\n'))
for a, n in ((100, "Hollow Forest"), (200, "Star Kitchen"), (228980, "Steamworks Common Redistributables")): (F / f"steamapps/appmanifest_{a}.acf").write_text(tree("AppState", inside=f'\t"appid"\t\t"{a}"\n\t"name"\t\t"{n}"\n\t"installdir"\t\t"{n}"\n'))
(F / "steamapps/compatdata/100/pfx/user.reg").write_text('WINE REGISTRY Version 2\n\n[Control Panel\\\\Desktop] 1\n#time=1\n"LogPixels"=dword:00000060\n"Wheel"="3"\n\n[Other] 1\n"LogPixels"=dword:00000001\n')
X
g() { python3 -I "$S/game.py" "$@"; }

echo "== games"; [ -n "${SHOW:-}" ] && g state
g state | val '[x["name"] for x in d["games"]], d["games"][0]["options"], d["running"]' | grep -qxF "(['Hollow Forest', 'Star Kitchen'], 'A=\"x y\" %command%', False)" && ok "games, without Steam's own parts" || no "games"

echo "== builds of Proton"
python3 - "$T/web" <<'X'
import hashlib, io, json, sys, tarfile; from pathlib import Path; W = Path(sys.argv[1])
def pack(name, files, top=True):
    b = io.BytesIO()
    with tarfile.open(fileobj=b, mode="w:gz") as t:
        for n, text in files.items():
            i = tarfile.TarInfo(f"{name}/{n}" if top else n); i.size = len(text); i.mode = 0o755; t.addfile(i, io.BytesIO(text.encode()))
    return b.getvalue()
vdf = '"compatibilitytools"{"compat_tools"{"%s"{"install_path" "." "display_name" "%s"}}}'
good = lambda n: pack(n, {"compatibilitytool.vdf": vdf % (n, n), "proton": "#!/bin/sh\n", "files/share/default_pfx/user.reg": "WINE REGISTRY Version 2\n\n[Control Panel\\\\Desktop] 1\n\"Wheel\"=\"3\"\n"})
all_ = {"GE-Good": good("GE-Good"), "GE-Broken": good("GE-Broken"), "GE-Other": pack("GE-Other", {"readme": "hi"})}
rows = []
for n, b in all_.items():
    (W / f"{n}.tar.gz").write_bytes(b); (W / f"{n}.sha512sum").write_text(hashlib.sha512(b if n != "GE-Broken" else b"x").hexdigest() + f"  {n}.tar.gz\n")
    rows.append({"tag_name": n, "published_at": "2026-01-02T03:04:05Z", "assets": [{"name": f"{n}{e}", "size": len(b), "browser_download_url": f"PORT/{n}{e}"} for e in (".tar.gz", ".sha512sum")]})
rows.append({"tag_name": "GE-NoSum", "published_at": "2026-01-02T03:04:05Z", "assets": [{"name": "GE-NoSum.tar.gz", "size": 1, "browser_download_url": "PORT/x"}]})
(W / "list").write_text(json.dumps(rows))
X
cat > "$T/web.py" <<'X'
import http.server, sys; from pathlib import Path; W = Path(sys.argv[1])
class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_GET(self):
        p = self.path.split("?")[0]; f = W / p.rsplit("/", 1)[-1]
        b = (W / "list").read_text().replace("PORT", f"http://127.0.0.1:{s.server_port}").encode() if p.endswith("/releases") else f.read_bytes() if f.is_file() else None
        self.send_response(200 if b is not None else 404); self.end_headers(); self.wfile.write(b or b"")
s = http.server.ThreadingHTTPServer(("127.0.0.1", 0), H); print(s.server_port, flush=True); s.serve_forever()
X
exec 8< <(exec python3 "$T/web.py" "$T/web"); web=$!; read -r port <&8
export ARARYA_GAME_GITHUB=http://127.0.0.1:$port ARARYA_GAME_DAWN=http://127.0.0.1:$port ARARYA_CURSORS=http://127.0.0.1:$port
g catalog | val '[r["tag"] for r in d["sources"][0]["rows"]]' | grep -qxF "['GE-Good', 'GE-Broken', 'GE-Other']" && ok "the list, without one that has no checksum" || no "catalog"
g get ge GE-Good | val 'd["done"]' | grep -qx True && [ -x "$F/compatibilitytools.d/GE-Good/proton" ] && ok "installs one" || no "get"
grep -q '"LogPixels"=dword:0000009a' "$F/compatibilitytools.d/GE-Good/files/share/default_pfx/user.reg" && grep -q '"Segoe UI"="Arial"' "$F/compatibilitytools.d/GE-Good/files/share/default_pfx/user.reg" && ok "new Windows folders fit the screen" || no "default"
g get ge GE-Broken | grep -q "does not match its checksum" && ok "refuses a damaged one" || no "checksum"
g get ge GE-Other | grep -q "not a build of Proton" && ok "refuses something else" || no "other"
[ "$(ls -A "$F/compatibilitytools.d")" = GE-Good ] && ok "leaves nothing behind" || no "left"

echo "== save"
cp "$F/config/config.vdf" "$T/before"
g save '{"games": {"100": {"tool": "GE-Good", "options": "gamemoderun B=\"p q\" %command% -x"}, "200": {"tool": "GE-Good"}}}' | grep -q '"done": true' && ok "saves" || no "save"
g state | val '[(x["tool"], x["options"], x["look"]) for x in d["games"]]' | grep -qxF "[('GE-Good', 'gamemoderun B=\"p q\" %command% -x', True), ('GE-Good', '', False)]" && ok "and reads it back, with the size and letters" || no "read back"
grep -qF 'two lines"' "$F/config/config.vdf" && [ "$(stat -c %a "$F/config/config.vdf" "$F/config/config.vdf.before-ararya" | sort -u)" = 600 ] && cmp -s "$T/before" "$F/config/config.vdf.before-ararya" && ok "the rest stays, private, with a copy of before" || no "rest"
grep -A3 '^\[Other\]' "$F/steamapps/compatdata/100/pfx/user.reg" | grep -q 'dword:00000001' && grep -q '"Wheel"="3"' "$F/steamapps/compatdata/100/pfx/user.reg" && ok "other Windows settings stay" || no "registry"
g look 100 off | grep -q done && ! grep -q 0000009a "$F/steamapps/compatdata/100/pfx/user.reg" && ok "size switched off for one game" || no "look off"
g look 200 on | grep -q "Start the game once" && ok "a game that never ran" || no "never ran"
g save '{"games": {"100": {"tool": "nope"}}}' | grep -q "not installed" && ok "refuses a build that is not there" || no "unknown"
g drop GE-Good | grep -q "Hollow Forest uses it" && ok "a build in use stays" || no "in use"
g save '{"games": {"100": {"tool": "", "options": ""}, "200": {"tool": ""}}}' >/dev/null; ! grep -q GE-Good "$F/config/config.vdf" && ! grep -q LaunchOptions "$F/userdata/1/config/localconfig.vdf" && ok "Steam decides again" || no "clear"
g drop GE-Good | grep -q done && [ -d "$HOME/trash/GE-Good" ] && ok "to the trash" || no "drop"

echo "== other shops and your own games"
mkdir -p "$HOME/Stuff/Moon Base/bin" "$XDG_CONFIG_HOME/heroic/store_cache" "$XDG_CONFIG_HOME/heroic/images-cache" "$XDG_DATA_HOME/lutris"; touch "$HOME/Stuff/Moon Base/bin/moon base.exe" "$HOME/Stuff/notes.txt"
cat > "$T/bin/umu-run" <<X
#!/bin/sh
mkdir -p "\$WINEPREFIX/drive_c"; [ -e "\$WINEPREFIX/user.reg" ] || printf 'WINE REGISTRY Version 2\n' > "\$WINEPREFIX/user.reg"
echo "umu [\$PROTONPATH] A=\$A \$*" >> $T/said
X
printf '#!/bin/sh\necho lead >> %s/said; exec "$@"\n' "$T" > "$T/bin/lead"; chmod +x "$T"/bin/*
g get ge GE-Good >/dev/null
g add "file://$HOME/Stuff/Moon%20Base/bin/moon%20base.exe" | grep -q '"own:moon-base"' && g state | val '[(x["name"], x["tool"]) for x in d["games"] if x["from"] == "Added by you"]' | grep -qxF "[('Moon Base', 'GE-Good')]" && ok "your own, with a good name and Proton" || no "add"
g add "$HOME/Stuff/notes.txt" | grep -q "Choose a Windows program" && g add "$HOME/Stuff/Moon Base/bin/moon base.exe" | grep -q "already here" && ok "nothing else, and not twice" || no "add twice"
g save '{"games": {"own:moon-base": {"options": "A=\"x y\" lead %command% -dx11 \"two words\""}}}' | grep -q '"done": true' && g run own:moon-base | grep -q done && grep -qF "umu [$F/compatibilitytools.d/GE-Good] A=x y $HOME/Stuff/Moon Base/bin/moon base.exe -dx11 two words" "$T/said" && grep -qx lead "$T/said" && ok "runs with its Proton and options" || no "run"
grep -q '"LogPixels"=dword:0000009a' "$HOME/Games/Ararya/moon-base/user.reg" && ok "in the size of the screen" || no "own look"
g save '{"games": {"own:moon-base": {"options": "A=\"x"}}}' | grep -q "quotation mark" && ok "refuses half a quotation" || no "quote"
echo '{"library": [{"app_name": "Fox", "title": "Fox Run", "is_installed": true, "runner": "legendary", "install": {"install_path": "/x"}}, {"app_name": "Nope", "title": "Nope", "is_installed": false}]}' > "$XDG_CONFIG_HOME/heroic/store_cache/legendary_library.json"
g save '{"games": {"heroic:legendary:Fox": {"tool": "GE-Good"}}}' | grep -q '"done": true' && g state | val '[(x["name"], x["tool"], x["from"]) for x in d["games"] if x["id"].startswith("heroic")]' | grep -qxF "[('Fox Run', 'GE-Good', 'Epic')]" && ok "Heroic, only what is installed" || no "heroic"
python3 -c 'import sqlite3, sys; d = sqlite3.connect(sys.argv[1]); d.execute("CREATE TABLE games (id, slug, name, runner, directory, lastplayed, playtime, installed)"); d.executemany("INSERT INTO games VALUES (?, ?, ?, ?, ?, ?, ?, ?)", [(1, "a", "Blizz", "wine", "/a", 5, 1.5, 1), (2, "b", "Gone", "wine", "/b", 5, 1, 0), (3, "c", "Double", "steam", "/c", 5, 1, 1)]); d.commit()' "$XDG_DATA_HOME/lutris/pga.db"
g state | val '[(x["name"], x["minutes"]) for x in d["games"] if x["from"] == "Lutris"]' | grep -qxF "[('Blizz', 90)]" && ok "Lutris" || no "lutris"
g play "heroic:x:../../y" | grep -q "Unknown game" && g play "lutris:1;ls" | grep -q "Unknown game" && ok "refuses a strange name" || no "strange"
g forget own:moon-base | grep -q done && [ -e "$HOME/Games/Ararya/moon-base/user.reg" ] && ok "taken off the list, saves stay" || no "forget"

echo "== names, pictures, and what an installer installed"
A=$HOME/Stuff/Fox_setup_1.2.exe; touch "$A"; printf '\x89PNG small' > "$HOME/Stuff/fox.png"
g add "$A" | grep -q '"own:fox"' && g state | val '[(x["name"], x["installer"]) for x in d["games"] if x["id"] == "own:fox"]' | grep -qxF "[('Fox', True)]" && ok "an installer gets a readable name" || no "installer name"
D=$HOME/Games/Ararya/fox/drive_c; mkdir -p "$D/Program Files/Fox/data" "$D/users/me/Desktop" "$D/proton_shortcuts/icons/16x16/apps" "$D/proton_shortcuts/icons/256x256/apps"; touch "$D/Program Files/Fox/fox.exe" "$D/Program Files/Fox/unins.exe" "$D/Program Files/Fox/data/other.exe"
printf '[Desktop Entry]\nName=Fox Two\nIcon=1_fox.0\n' > "$D/proton_shortcuts/Fox Two.desktop"; printf '\x89PNG 16' > "$D/proton_shortcuts/icons/16x16/apps/1_fox.0.png"; printf '\x89PNG 256' > "$D/proton_shortcuts/icons/256x256/apps/1_fox.0.png"
python3 - "$D" <<'X'
import struct, sys
def lnk(name, target, args=""):
    t = target.encode() + b"\0"; info = struct.pack("<7I", 28 + len(t), 28, 1, 0, 28, 0, 0) + t
    b = bytearray(76); b[:4] = b"L\0\0\0"; b[20:24] = struct.pack("<I", 2 | 128 | (32 if args else 0))
    open(f"{sys.argv[1]}/users/me/Desktop/{name}.lnk", "wb").write(bytes(b) + info + (struct.pack("<H", len(args)) + args.encode("utf-16-le") if args else b""))
lnk("Fox", r"C:\program files\Fox\FOX.exe"); lnk("Fox Two", r"C:\Program Files\Fox\fox.exe", '--save "D:\\my files" -x'); lnk("Uninstall Fox", r"C:\Program Files\Fox\unins.exe"); lnk("Gone", r"C:\Program Files\Fox\gone.exe"); lnk("Out", r"C:\..\..\x.exe")
X
mv "$D/users/me/Desktop/Fox Two.lnk" "$T/"; g state | val '[(x["name"], x["instead"]) for x in d["new"]]' | grep -qxF "[('Fox', True)]" && ok "finds what was installed, without its uninstaller" || { g state | val 'd["new"]'; no "found"; }
mv "$T/Fox Two.lnk" "$D/users/me/Desktop/"
g state | val 'sorted((x["name"], x["from"], x["launcher"], x["cover"] != "") for x in d["games"] if x["id"][:7] == "own:fox"), d["new"], [(x["name"], x["id"]) for x in d["launchers"]]' | grep -qxF "([('Fox', 'Fox', True, False), ('Fox Two', 'Fox', False, True)], [], [('Fox', 'own:fox')])" && ok "a launcher becomes a shop by itself, and its game comes to the shelf" || no "take"
g run own:fox-two | grep -q done && grep -qF "$D/Program Files/Fox/fox.exe --save D:\\my files -x" "$T/said" && [ ! -d "$HOME/Games/Ararya/fox-two" ] && ok "starts in the same Windows, with its own arguments" || no "arguments"
cp "$D/users/me/Desktop/Fox Two.lnk" "$D/users/me/Desktop/Fox Three.lnk"; g state | val '[x["from"] for x in d["games"] if x["name"] == "Fox Three"], d["new"]' | grep -qxF "(['Fox'], [])" && ok "what the launcher installs later comes by itself" || no "follow"
g forget own:fox-three | grep -q done && g state | val '[x for x in d["games"] if x["name"] == "Fox Three"], d["new"]' | grep -qxF "([], [])" && ok "and one that you took off stays off" || no "came back"
python3 -I - "$S" "$T" <<'P' && ok "the pictures of HoYoPlay, from the store of its browser" || no "hoyo"
import sys, json, gzip, struct, subprocess, os
from pathlib import Path
sys.dont_write_bytecode = True; sys.path.insert(0, sys.argv[1])
T = Path(sys.argv[2]); os.environ["XDG_DATA_HOME"] = str(T / "hoyodata"); os.environ["XDG_CONFIG_HOME"] = str(T / "hoyoconf")
from parts.game import hoyo
c = T / "hoyo/drive_c/users/me/AppData/Roaming/Cognosphere/HYP/1_0/fedata/Cache/Cache_Data"; c.mkdir(parents=True)
pic = subprocess.run(["ffmpeg", "-v", "error", "-f", "lavfi", "-i", "color=red:s=640x360", "-frames:v", "1", "-c:v", "libwebp", "-f", "image2pipe", "-"], capture_output=True).stdout
at = "https://x.example/"; g = lambda b, u: {"biz": b, "display": {"background": {"url": at + u}, "logo": None}}
pages = [(at + "api/getGames?a=1", gzip.compress(json.dumps({"data": {"games": [g("hk4e_global", "a.webp"), g("other", "a.webp")]}}).encode())), (at + "a.webp", pic)]
rows = bytearray(8192)
for i, (u, b) in enumerate(pages):
    (c / f"f_{i + 1:06x}").write_bytes(b); k = ("1/0/" + u).encode(); r = bytearray(256)
    struct.pack_into("<iI", r, 32, len(k), 0); struct.pack_into("<i", r, 44, len(b)); struct.pack_into("<I", r, 60, 0x80000000 | i + 1); r[96:96 + len(k)] = k; rows += r
for i in range(4): (c / f"data_{i}").write_bytes(rows if i == 1 else b"")
games = {n: {"id": n, "from": "HoYoPlay", "prefix": str(T / "hoyo"), "options": "--game=hk4e_global", "cover": "", "mine": m} for n, m in (("a", False), ("b", True))}
games["own:h"] = {"id": "own:h", "from": "HoYoPlay", "prefix": str(T / "hoyo"), "options": "", "cover": "", "exe": str(T / "none.exe")}
for x in games.values(): x["played"] = 0
hoyo.paint(games, {str(T / "hoyo"): ("HoYoPlay", "own:h")})
f = Path(games["a"]["cover"]); assert f.read_bytes()[:3] == b"\xff\xd8\xff" and not games["b"]["cover"] and games["own:h"]["hero"] == str(f)
assert [x.name for x in f.parent.glob("*.jpg")] == [f.name]
P
grep -q NoTrayItemsDisplay "$HOME/Games/Ararya/fox/user.reg" || { g run own:fox >/dev/null; grep -q '"NoTrayItemsDisplay"=dword:00000001' "$HOME/Games/Ararya/fox/user.reg"; } && ok "no loose tray window of a launcher" || no "tray"
g forget own:fox all | grep -q "Fox Two lives in the same Windows" && [ -d "$D" ] && ok "a Windows that two use stays" || no "shared"
g add "$D/Program Files/Fox/data/other.exe" >/dev/null && python3 -c 'import json, sys; b = json.load(open(sys.argv[1])); print({g["prefix"].rsplit("/", 1)[1] for g in b.values() if g["exe"].endswith("other.exe")})' "$XDG_CONFIG_HOME/ararya/games.json" | grep -qx "{'fox'}" && ok "a program in there keeps its Windows" || no "home of"
g set own:fox "{\"exe\": \"$HOME/Stuff/notes.txt\"}" | grep -q "Choose a Windows program" && touch "$HOME/Stuff/other fox.exe" && g set own:fox "{\"exe\": \"$HOME/Stuff/other fox.exe\"}" | grep -q done && g state | val '[x["folder"] for x in d["games"] if x["id"] == "own:fox"]' | grep -qF "$HOME/Stuff" && ok "another program for a game" || no "exe"
g set 200 "{\"name\": \" My  Kitchen \", \"cover\": \"$HOME/Stuff/fox.png\"}" | grep -q done && g state | val '[(x["name"], x["given"], x["mine"]) for x in d["games"] if x["id"] == "200"]' | grep -qxF "[('My Kitchen', 'Star Kitchen', True)]" && g set 200 '{"name": "", "cover": ""}' >/dev/null && g state | val '[x["name"] for x in d["games"] if x["id"] == "200"]' | grep -qxF "['Star Kitchen']" && ok "a name and a picture for a Steam game, and back" || no "faces"
g set 200 '{"exe": "/bin/sh"}' | grep -q "cannot be set" && g set 200 "{\"cover\": \"$HOME/Stuff/notes.txt\"}" | grep -q "can not be used" && g set "../x" '{"name": "a"}' | grep -q "Unknown" && ok "refuses the rest" || no "refuse"

echo "== anime games and HoYoPlay"
A=$F/compatibilitytools.d
dw() { mkdir -p "$A/$1"; touch "$A/$1/proton"; printf '"compatibilitytools"\n{\n"compat_tools"\n{\n"%s"\n{\n"display_name" "%s"\n}\n}\n}\n' "$1" "$1" > "$A/$1/compatibilitytool.vdf"; }
mkdir -p "$HOME/Stuff/Honkai"; touch "$HOME/Stuff/Honkai/StarRail.exe"; g add "$HOME/Stuff/Honkai/StarRail.exe" "Star Rail" >/dev/null
g play own:star-rail | grep -q "need DW-Proton" && ok "an anime game waits for DW-Proton" || no "without"
dw dwproton-11.0-9-x86_64; dw dwproton-11.0-20-x86_64
g save '{"games": {"own:star-rail": {"tool": "GE-Good"}}}' >/dev/null; g run own:star-rail | grep -q done && grep -qF "umu [$A/dwproton-11.0-20-x86_64] A= $HOME/Stuff/Honkai/StarRail.exe" "$T/said" && ok "and always runs with the newest, 20 after 9" || no "newest"
g state | val 'd["dw"], [(x["name"], x["anime"], x["tool"]) for x in d["games"] if x.get("anime")]' | grep -qxF "('dwproton-11.0-20-x86_64', [('Star Rail', 'known', 'dwproton-11.0-20-x86_64')])" && ok "knows which ones they are" || no "known"
g drop dwproton-11.0-20-x86_64 | grep -q "Star Rail uses it" && ok "the newest stays" || no "drop newest"
mkdir -p "$HOME/Stuff/Quiet"; touch "$HOME/Stuff/Quiet/tale.exe"; g add "$HOME/Stuff/Quiet/tale.exe" "Quiet Tale" >/dev/null; g anime own:quiet-tale on >/dev/null; g state | val '[x["tool"] for x in d["games"] if x.get("anime") == "marked"]' | grep -qxF "['dwproton-11.0-20-x86_64']" && g anime own:quiet-tale off >/dev/null && g state | val '[x["name"] for x in d["games"] if x.get("anime") == "marked"]' | grep -qxF "[]" && ok "one that you mark, and back" || no "marked"
g forget own:star-rail >/dev/null; g forget own:quiet-tale >/dev/null; rm -r "$A"/dwproton-*
printf 'MZ nothing' > "$T/web/hoyo.exe"; ARARYA_GAME_HOYO=http://127.0.0.1:$port/hoyo.exe g hoyoplay | grep -qE "Not a safe download|not the installer" && ! ls -A "$XDG_DATA_HOME/ararya/game" | grep -q exe && ok "refuses what is not HoYoPlay" || no "hoyoplay"
python3 -I - "$S" "$T" "$port" <<'P' && ok "a new version of HoYoPlay goes in, and a damaged one does not" || no "update"
import sys, os, json, hashlib, zipfile, contextlib, io
from pathlib import Path
sys.dont_write_bytecode = True; sys.path.insert(0, sys.argv[1]); T = Path(sys.argv[2])
from parts.game import found, hoyo, hoyoplay, shelf
d = T / "up/drive_c/Program Files/HoYoPlay"; (d / "1.20.1.392").mkdir(parents=True); (d / "launcher.exe").write_text("old"); (d / "config.ini").write_text("mine")
def pack(*names):
    z = T / "web/up.zip"
    with zipfile.ZipFile(z, "w") as f: [f.writestr(n, "new") for n in names]
    return {"version": "1.21.0.394", "url": f"http://127.0.0.1:{sys.argv[3]}/up.zip", "size": z.stat().st_size, "md5": hashlib.md5(z.read_bytes()).hexdigest()}
hoyoplay.version = lambda f: "1.21.0.394" if (f / "launcher.exe").read_text() == "new" else "1.20.1.392"
found.shops = lambda: {str(T / "up"): ("HoYoPlay", "own:h")}; shelf.book = lambda: {"h": {"name": "HoYoPlay", "exe": str(d / "launcher.exe"), "prefix": str(T / "up")}}
def go(o):
    hoyo.offered = lambda at: o
    with contextlib.redirect_stdout(io.StringIO()):
        try: return hoyoplay.update("own:h")
        except hoyoplay.Bad as e: return str(e)
right = pack("1.21.0.394/launcher.exe", "1.21.0.394/HYP.exe", "uninstall.exe"); was = sorted(x.name for x in d.iterdir())
assert "checksum" in go({**right, "md5": "0" * 32}); assert "safe" in go({**right, "url": "https://example.com/up.zip"})
assert "not an update" in go(pack("1.21.0.394/launcher.exe", "1.21.0.394/HYP.exe", "../out")); assert (d / "launcher.exe").read_text() == "old" and sorted(x.name for x in d.iterdir()) == was
right = pack("1.21.0.394/launcher.exe", "1.21.0.394/HYP.exe", "uninstall.exe"); assert go(right) == {"done": True, "version": "1.21.0.394"}
assert (d / "launcher.exe").read_text() == "new" and (d / "1.21.0.394/HYP.exe").exists() and (d / "config.ini").read_text() == "mine" and not list(d.glob(".ararya*")); assert "up to date" in go(right)
P

echo "== GameMode"
cat > "$T/bin/gamemoded" <<X
#!/bin/sh
f=$T/on-\${1#-?}; case \$1 in -s*) [ -e "\$f" ] && echo "gamemode is active and [\${1#-s}] registered" || echo "gamemode is inactive";; -r*) echo "gamemoded \$1" >> $T/said; [ -e "\$f" ] && rm "\$f" || touch "\$f";; esac
X
chmod +x "$T/bin/gamemoded"; g add "$HOME/Stuff/Moon Base/bin/moon base.exe" "Night Base" >/dev/null; g play own:night-base >/dev/null; grep -q "game.py mind own:night-base" "$T/said" && ok "one stands beside every game" || no "mind"
python3 -I - "$S" "$T" <<'P' && ok "on by itself, off and on again while it runs, and the launcher does not count" || no "boost"
import os, subprocess, sys, threading, time; from pathlib import Path
sys.dont_write_bytecode = True; sys.path.insert(0, sys.argv[1]); T = Path(sys.argv[2])
from parts.game import boost, found, shelf, starting
starting.mind = lambda a: None; boost.EVERY = .1; boost.GONE = .5; k = "night-base"; pre = shelf.book()[k]["prefix"]
game = subprocess.Popen(["sleep", "30"], env={**os.environ, "WINEPREFIX": pre}); f = T / f"on-{game.pid}"; t = threading.Thread(target=boost.mind, args=("own:" + k,)); t.start()
def wait(yes):
    end = time.time() + 5
    while f.exists() != yes and time.time() < end: time.sleep(.05)
    assert f.exists() == yes
wait(True); time.sleep(.5); assert f.exists()
boost.switch("own:" + k, False); wait(False); boost.switch("own:" + k, True); wait(True); boost.switch("all", False); wait(False); boost.switch("all", True); wait(True)
game.kill(); game.wait(); t.join(5); assert not t.is_alive()
boost.program = {1: "c:/program files/hoyoplay/1.2.3/hyp.exe", 2: "c:/program files/hoyoplay/games/genshin impact game/genshinimpact.exe", 3: "c:/windows/system32/explorer.exe", 4: "d:/zzz/zenlesszonezero.exe"}.get; boost.memory = lambda p: 900 << 20
assert boost.games({1, 2, 3, 4}, "hoyoplay") == {2, 4}
P
rm "$T/bin/gamemoded"
U=$A/GE-Good/user_settings.py
printf '#!/bin/sh\n[ "$1" = monitors ] && echo "%s"\n' '[{\"focused\":true,\"scale\":1.6,\"refreshRate\":60.0,\"availableModes\":[\"2560x1600@60.00Hz\",\"2560x1600@239.96Hz\"]}]' > "$T/bin/hyprctl"
echo 'echo "$@" >> '"$T/said" >> "$T/bin/hyprctl"
rm -f "$U"; g play own:night-base >/dev/null; grep -q "dxvk.maxFrameRate=240" "$U" && grep -q '"VKD3D_FRAME_RATE": "240"' "$U" && ok "as many frames as the fastest screen can show" || no "frames"
g frames 60 | grep -q done && grep -q "maxFrameRate=60" "$U" && g frames none | grep -q done && [ ! -e "$U" ] && echo 'user_settings = {"A": "1"}' > "$U" && g frames screen | grep -q done && grep -qx 'user_settings = {"A": "1"}' "$U" && g frames 5 | grep -q "from 15" && ok "another number, none, and a file of yours stays" || no "frames choose"
rm "$U"
g forget own:night-base >/dev/null

echo "== PlayStation"
P="$HOME/Discs"; mkdir -p "$P/ps2" "$P/More" "$P/BLUS/PS3_GAME" "$HOME/.config/rpcs3/dev_hdd0/game/NPUB12345/USRDIR"
cat > "$T/discs.py" <<'X'
import struct, sys
p, home = sys.argv[1:]
def iso(name, system, cnf="", ps3=False):
    b = bytearray(2048 * 40); v = 16 * 2048
    b[v:v+6] = b"\x01CD001"; b[v+8:v+40] = system.ljust(32).encode()
    if ps3: b[2048:2060] = b"PlayStation3"
    b[v+158:v+162] = struct.pack("<I", 20); b[v+166:v+170] = struct.pack("<I", 2048)
    if cnf:
        n = b"SYSTEM.CNF;1"; r = bytearray(33) + n; r[0] = 48; r[2:6] = struct.pack("<I", 22); r[10:14] = struct.pack("<I", len(cnf)); r[32] = len(n)
        b[20*2048+68:20*2048+68+len(r)] = r; b[22*2048:22*2048+len(cnf)] = cnf.encode()
    open(f"{p}/{name}", "wb").write(b)
def sfo(name, **k):
    keys, data, rows = b"", b"", b""
    for a, t in sorted(k.items()):
        d = t.encode() + b"\0"; rows += struct.pack("<HHIII", len(keys), 0x204, len(d), len(d), len(data)); keys += a.encode() + b"\0"; data += d
    at = 20 + len(rows); open(name, "wb").write(struct.pack("<4s4I", b"\0PSF", 257, at, at + len(keys), len(k)) + rows + keys + data)
iso("More/One Game (USA) [v1].iso", "PLAYSTATION", "BOOT = cdrom:\\SLUS"); iso("More/Two_Game.iso", "PLAYSTATION", "BOOT2 = cdrom0:\\SLUS"); iso("More/Hand.iso", "PSP GAME"); iso("More/linux.iso", "LINUX")
open(p + "/More/Race (Track 1).bin", "wb").write(b"x"); open(p + "/More/Race.cue", "w").write('FILE "Race (Track 1).bin" BINARY\n')
open(p + "/ps2/Packed.chd", "wb").write(b"MComprHD" + bytes(100))
sfo(p + "/BLUS/PS3_GAME/PARAM.SFO", TITLE="Big Disc", CATEGORY="DG"); g = home + "/.config/rpcs3/dev_hdd0/game/NPUB12345"; sfo(g + "/PARAM.SFO", TITLE="Small Shop Game", CATEGORY="HG"); open(g + "/USRDIR/EBOOT.BIN", "w").close()
X
python3 -I "$T/discs.py" "$P" "$HOME"
for e in pcsx2-qt rpcs3; do printf '#!/bin/sh\necho "%s $*" >> %s/said\n' $e "$T" > "$T/bin/$e"; done; chmod +x "$T"/bin/*
g folder "file://$HOME" | grep -q "not everything" && g folder "file://$P" | grep -q done && ok "a folder, not the whole home" || no "folder"
want="[('Big Disc', 'PlayStation 3'), ('Hand', 'PSP'), ('One Game', 'PlayStation'), ('Packed', 'PlayStation 2'), ('Race', 'PlayStation'), ('Small Shop Game', 'PlayStation 3'), ('Two Game', 'PlayStation 2')]"
g state | val 'sorted((x["name"], x["from"]) for x in d["games"] if x["id"][:3] == "ps:")' | grep -qxF "$want" && ok "knows the console of each disc, and leaves out the rest" || { g state | val '[(x["name"], x["from"]) for x in d["games"] if x["id"][:3] == "ps:"]'; no "consoles"; }
idof() { g state | val "[x['id'] for x in d['games'] if x['name'] == '$1'][0]"; }
g run "$(idof 'Two Game')" | grep -q done && grep -qxF "pcsx2-qt -batch -fullscreen -- $P/More/Two_Game.iso" "$T/said" && ok "PCSX2" || no "pcsx2"
g run "$(idof 'Small Shop Game')" | grep -q done && grep -qxF "rpcs3 --no-gui --fullscreen %RPCS3_GAMEID%:NPUB12345" "$T/said" && ok "RPCS3" || no "rpcs3"
g state | val '[c["set"] for c in d["consoles"] if c["id"] == "ps2"]' | grep -qx '\[False\]' && mkdir -p "$XDG_CONFIG_HOME/PCSX2/bios" && head -c 200000 /dev/zero > "$XDG_CONFIG_HOME/PCSX2/bios/a.bin" && g state | val '[c["set"] for c in d["consoles"] if c["id"] == "ps2"]' | grep -qx '\[True\]' && ok "sees the BIOS" || no "bios"
g unfolder "$P" | grep -q done && [ -e "$P/More/Two_Game.iso" ] && ok "folder taken off, discs stay" || no "unfolder"

echo "== set up"
W=$T/fresh; mkdir -p "$W"; printf '#[multilib-testing]\n#Include = /a\n\n#[multilib]\n#Include = /b\n\n#[own]\n#Include = /c\n' > "$T/pacman.conf"
printf '#!/bin/sh\n[ "$1" = -Qq ] && { cat %s/have 2>/dev/null; exit 0; }\necho "pacman $*" >> %s/did; shift 2; printf "%%s\\n" "$@" >> %s/have\n' "$W" "$W" "$W" > "$W/pacman"
printf '#!/bin/sh\nexec "$@"\n' > "$W/sudo"; printf '#!/bin/sh\necho 1048576\n' > "$W/sysctl"; printf '#!/bin/sh\nexit 1\n' > "$W/modinfo"; printf '#!/bin/sh\necho "        deviceName         = Card One"; echo "        deviceName        = llvmpipe"\n' > "$W/vulkaninfo"
printf '#!/bin/sh\necho "gamemode:x:1:"\n' > "$W/getent"; printf '#!/bin/sh\necho "usermod $*" >> %s/did\n' "$W" > "$W/usermod"; chmod +x "$W"/*
s() { PATH=$W:$PATH ARARYA_PACMAN_CONF=$T/pacman.conf bash "$S/gaming.sh" "$@"; }
s check > "$T/out"; grep -q '^0|32-bit packages|.*|1$' "$T/out" && ok "sees what is off" || { cat "$T/out"; no "check"; }
echo n | s install > "$T/out"; grep -q "Nothing was changed" "$T/out" && [ ! -e "$W/did" ] && ok "a no changes nothing" || no "no"
printf 'y\n\n' | s install > "$T/out" && grep -q '^pacman -Syu --needed .*vulkan-icd-loader' "$W/did" && [ "$(grep -v '^#' "$T/pacman.conf" | xargs)" = "[multilib] Include = /b" ] && [ -e "$T/pacman.conf.before-ararya" ] && ok "turns on multilib only, with an update" || { cat "$T/out"; no "install"; }
[ "$(sort "$W/have" | uniq -d | wc -l)" = 0 ] && ! s list | grep '|0|' && ok "nothing is missing after it" || no "missing"

echo "== GameMode and MangoHud"
mkdir -p "$XDG_CONFIG_HOME/MangoHud"; printf 'fps_limit=60 # mine\ncustom_text=hello\nfps=0' > "$XDG_CONFIG_HOME/MangoHud/MangoHud.conf"
g mangohud '{"fps": true, "gpu_temp": true, "position": "top-right", "cpu_stats": false}' | val '[d["hud"][k] for k in ("fps", "gpu_temp", "position", "cpu_stats", "fps_limit")]' | grep -qxF "[True, True, 'top-right', False, '60']" && grep -qx "custom_text=hello" "$XDG_CONFIG_HOME/MangoHud/MangoHud.conf" && ok "MangoHud, your lines stay" || no "hud"
g mangohud '{"position": "x\nexec=y"}' | grep -q "Unknown" && ok "refuses nonsense" || no "nonsense"
printf '[gpu]\nx=1\n[general]\nsoftrealtime=auto\n' > "$XDG_CONFIG_HOME/gamemode.ini"
g gamemode '{"first": true, "awake": false}' | val 'd["gamemode"]["first"], d["gamemode"]["awake"]' | grep -qxF "(True, False)" && grep -qx "softrealtime=auto" "$XDG_CONFIG_HOME/gamemode.ini" && ok "GameMode, your lines stay" || no "gamemode"

echo "== mouse cursor"
c() { python3 -I "$S/cursor.py" "$@"; }
c start | val 'd["now"], d["size"]' | grep -qxF "('Bibata-Modern-Ice', 24)" && [ -e "$XDG_DATA_HOME/icons/Bibata-Modern-Ice/cursors/left_ptr" ] && ok "Bibata Ice at first" || no "first"
grep -qx "Inherits=Bibata-Modern-Ice" "$XDG_DATA_HOME/icons/default/index.theme" && grep -q "setcursor Bibata-Modern-Ice 24" "$T/said" && ok "for every app" || no "every app"
c set Bibata-Modern-Ice 32 | grep -q '"size": 32' && c start | grep -q '"size": 32' && ok "another size stays" || no "size"
echo wrong > "$T/web/Bibata-Modern-Amber.tar.xz"; c set Bibata-Modern-Amber 24 | grep -q "not the one it should be" && [ ! -e "$XDG_DATA_HOME/icons/Bibata-Modern-Amber" ] && ok "refuses a changed file" || no "changed"
c set ../../x 24 | grep -q "not installed" && ok "refuses a path" || no "path"
c list | val 'len(d["rows"]) >= 6 and d["now"]' | grep -qx Bibata-Modern-Ice && ok "list" || no "list"

echo "== games of your own"
printf '#!/bin/sh\nexec sleep 50\n' > "$T/bin/umu-run"; chmod +x "$T/bin/umu-run"; printf '#!/bin/sh\necho "$@" >> %s/notes\n' "$T" > "$T/bin/notify-send"; chmod +x "$T/bin/notify-send"
mkdir -p "$HOME/Games/Moon"; echo x > "$HOME/Games/Moon/moon.exe"; echo x > "$HOME/Games/Moon/c.png"; id=$(g add "$HOME/Games/Moon/moon.exe" Moon | val 'd["id"]'); W=$HOME/Games/Ararya/${id#own:}; mkdir -p "$W/drive_c"; echo "WINE REGISTRY Version 2" > "$W/user.reg"
g set "$id" "{\"name\":\"Moon 2\",\"cover\":\"$HOME/Games/Moon/c.png\"}" | grep -q done && g state | val '[(x["name"], x["cover"][-5:]) for x in d["games"] if x["id"][:4] == "own:"]' | grep -qF "('Moon 2', 'c.png')" && g set "$id" '{"cover":"/etc/passwd"}' | grep -q "can not be used" && ok "a name and a picture of your own" || no "set"
WINEPREFIX=$W sleep 60 & other=$!; WINEPREFIX=$T/else sleep 60 & far=$!
python3 -I "$S/game.py" run "$id" >/dev/null & r=$!; sleep 1; g stop "$id" | grep -q done && ! kill -0 $other 2>/dev/null && kill -0 $far && wait $r && ok "a game that hangs is closed, and nothing else" || no "stop"; kill $far 2>/dev/null || true
printf '#!/bin/sh\nexit 3\n' > "$T/bin/umu-run"; g run "$id" >/dev/null; grep -q "closed right away" "$T/notes" && ok "says so when a game does not start" || no "says"
for i in 1 2 3 4 5 6; do echo x > "$HOME/Games/Moon/g$i.exe"; g add "$HOME/Games/Moon/g$i.exe" "G$i" >/dev/null & done; wait $(jobs -p | grep -v "^${web:-0}$") 2>/dev/null || true; [ "$(python3 -c "import json; print(sum(g['name'] in ('G1', 'G2', 'G3', 'G4', 'G5', 'G6') for g in json.load(open('$XDG_CONFIG_HOME/ararya/games.json')).values()))")" = 6 ] && ok "six added at once are all there" || no "at once"
g forget "$id" all | grep -q done && [ ! -e "$W" ] && [ -e "$HOME/Games/Moon/moon.exe" ] && ok "removed with its Windows, the game stays" || no "forget"
echo '{broken' > "$XDG_CONFIG_HOME/ararya/games.json"; g state >/dev/null; grep -q broken "$XDG_CONFIG_HOME/ararya/games.json.damaged" && ok "a damaged list is kept aside" || no "damaged"
