#!/usr/bin/env bash
# Ararya Store: Arch, Flathub and the AUR are stand-ins. Nothing is installed or removed.
set -euo pipefail
S=${SCRIPTS:-$HOME/.config/quickshell/scripts}; T=$(mktemp -d); trap 'kill ${W:-} 2>/dev/null || true; rm -rf "$T"' EXIT; mkdir -p "$T"/{bin,menus,sync}
ok() { echo "ok   $1"; }; no() { echo "FAIL $1"; tail -c 1500 "$T/out" 2>/dev/null; exit 1; }
cat > "$T/web.py" <<'P'
import hashlib, http.server, json, os, sys, urllib.parse
def hit(i, n, note, gets=1000, **k): return {"app_id": i, "name": n, "summary": note, "icon": f"https://x.test/{i}.png", "type": "desktop-application", "installs_last_month": gets, "keywords": []} | k
ALL = [hit("org.gimp.GIMP", "GNU Image Manipulation Program", "Change pictures", 50000, keywords=["GIMP", "Photoshop"]), hit("org.a.Player", "Player", "Plays music", 900), hit("com.spotify.Client", "Spotify", "Music from the internet", 90000), hit("org.evil.Pic", "Evil", "x", icon="file:///etc/passwd")]
class H(http.server.BaseHTTPRequestHandler):
    def log_message(s, *a): pass
    def say(s, d, code=200): b = json.dumps(d).encode(); s.send_response(code); s.end_headers(); s.wfile.write(b)
    def do_POST(s):
        q = json.loads(s.rfile.read(int(s.headers["Content-Length"])))["query"]; s.say({"hits": [h for h in ALL if q in (h["name"] + h["summary"] + " ".join(h["keywords"])).lower()]})
    def do_GET(s):
        u = urllib.parse.urlparse(s.path); p = u.path
        if os.path.exists(sys.argv[1] + "/off"): return s.say({}, 500)
        if p.startswith("/collection"): return s.say({"hits": ALL})
        if p == "/appstream/org.gimp.GIMP": return s.say({"name": "GIMP", "summary": "Pictures", "description": "<p>One &amp; two</p><ul><li>three</li></ul><script>x</script>", "icon": "https://x.test/g.png", "screenshots": [{"sizes": [{"width": "624", "height": "351", "src": "https://x.test/s.png"}, {"width": "1248", "height": "702", "src": "file:///etc/x"}]}], "urls": {"homepage": "javascript:x"}, "releases": [{"version": "3"}], "metadata": {"flathub::verification::verified": True}, "is_free_license": True})
        if p == "/summary/org.gimp.GIMP": return s.say({"download_size": 10, "installed_size": 20, "metadata": {"runtime": "org.gnome.Platform/x86_64/51", "permissions": {"shared": ["network"], "filesystems": ["host"], "session-bus": {"talk": ["org.freedesktop.Flatpak"]}}}})
        if p.startswith("/search/"): return s.say({"results": [{"Name": n, "Description": d, "NumVotes": v, "Popularity": v / 10} for n, d, v in (("spotify", "Music", 270), ("spotify-bin", "Music", 3), ("photoshop-cc", "Wine", 9))if urllib.parse.unquote(p[8:]) in n]})
        if p == "/info": return s.say({"results": [{"Name": "spotify", "Description": "Music", "NumVotes": 270, "Popularity": 9, "Version": "1", "OutOfDate": 5}] if "spotify" in urllib.parse.parse_qs(u.query)["arg[]"] else []})
        if p == "/gh/Donat/releases/latest":
            sums = hashlib.sha256(b"#!/bin/sh\necho donat\n").hexdigest() if not os.path.exists(sys.argv[1] + "/bad") else "0" * 64
            return s.say({"tag_name": "v1.2.3", "assets": [{"name": "donat-cli-v1.2.3-linux-x64", "digest": "x"}, {"name": "Donat-v1.2.3-linux-x64", "size": 21, "digest": "sha256:" + sums, "browser_download_url": f"http://127.0.0.1:{s.server.server_port}/file"}]})
        if p == "/gh/OpenKlip/releases/latest": new = os.path.exists(sys.argv[1] + "/newer"); return s.say({"tag_name": "v0.2.0" if new else "v0.1.0", "assets": [{"name": "OpenKlip-amd64.deb", "digest": "x"}, {"name": "OpenKlip-x86_64.AppImage", "size": 21, "digest": "sha256:" + hashlib.sha256(b"#!/bin/sh\necho newer\n" if new else b"#!/bin/sh\necho donat\n").hexdigest(), "browser_download_url": f"http://127.0.0.1:{s.server.server_port}/{'newer' if new else 'file'}/OpenKlip-x86_64.AppImage"}]})
        if p == "/raw/OpenKlip/master/crates/core/assets/openklip.png": s.send_response(200); s.end_headers(); s.wfile.write(b"icon"); return
        if p.startswith("/newer"): s.send_response(200); s.end_headers(); s.wfile.write(b"#!/bin/sh\necho newer\n"); return
        if p.startswith("/file"): s.send_response(200); s.end_headers(); s.wfile.write(b"#!/bin/sh\necho donat\n"); return
        s.say({}, 404)
s = http.server.ThreadingHTTPServer(("127.0.0.1", 0), H); open(sys.argv[1] + "/port", "w").write(str(s.server_port)); s.serve_forever()
P
python3 -I "$T/web.py" "$T" & W=$!; for _ in $(seq 50); do [ -s "$T/port" ] && break; sleep .1; done
export ARARYA_FLATHUB=http://127.0.0.1:$(cat "$T/port") ARARYA_AURWEB=http://127.0.0.1:$(cat "$T/port") XDG_CACHE_HOME=$T/cache XDG_DATA_HOME="$T/my data" ARARYA_GITHUB=http://127.0.0.1:$(cat "$T/port")/gh ARARYA_RAW=http://127.0.0.1:$(cat "$T/port")/raw XDG_RUNTIME_DIR=$T ARARYA_MENUS=$T/menus ARARYA_SYNC=$T/sync T
touch "$T/sync/core.db"; printf '[Desktop Entry]\nType=Application\nName=The Player\nIcon=player\nComment=Plays\n[Desktop Action x]\nName=No\n' > "$T/menus/player.desktop"; printf '[Desktop Entry]\nName=Hidden\nNoDisplay=true\n' > "$T/menus/gimp-x.desktop"
f() { printf '#!/bin/bash\n%s\n' "$2" > "$T/bin/$1"; chmod +x "$T/bin/$1"; }
f pacman 'info() { printf "Repository      : extra\nName            : %s\nVersion         : 1-1\nDescription     : It is %s\nRequired By     : None\nInstalled Size  : 2.00 MiB\nDownload Size   : 1.00 MiB\nURL             : https://%s.test\n\n" $1 $1 $1; }
case "$1" in -Q) echo "player 1-1"; echo "tool 2-1"; echo "sudo 1-1"; echo "mine-bin 1-1";; -Slq) printf "gimp\nplayer\ntool\nlibgimp\nkdenlive\n";; -Qmq) echo mine-bin;; -Qeq) printf "tool\nmine-bin\nplayer\n";;
-Qo) shift; for x; do case $x in *player*) echo "$x is owned by player 1-1";; *) echo "$x is owned by gimp 1-1";; esac; done;; -Qi) shift; for x; do info $x; done;; -Si) [ "$3" = none ] && exit 1; info $3;;
-Ss) [[ "gimp picture" == *"$2"* ]] && printf "extra/gimp 1-1\n    Change pictures\nextra/libgimp 1-1\n    gimp parts\n"; exit 0;; -S) printf "babl 100\ngimp 900\n";;
-Rs) p=${!#}; case $p in player) printf "libplay 50\nplayer 500\n";; tool) echo ":: removing tool breaks dependency tool required by player" >&2; exit 1;; kitty) printf "glibc 5\nkitty 6\n";; *) echo "error: target not found: $p" >&2; exit 1;; esac;; esac'
f sudo 'echo "sudo $*" >> "$T/did"'; f flatpak 'case "$1" in list) printf "org.a.Player\tPlayer\t1.0\t12.5 MB\tsystem\n";; remotes) cat "$T/remotes" 2>/dev/null;; info) exit 1;; *) echo "flatpak $*" >> "$T/did";; esac'
export PATH=$T/bin:$PATH
s() { python3 -I "$S/store.py" "$@" > "$T/out" 2>&1; }; j() { python3 -Ic "import json,sys; l=[json.loads(x) for x in open(sys.argv[1])]; d=l[-1]; print($1)" "$T/out"; }
is() { [ "$(j "$2")" = "$3" ] && ok "$1" || { echo "got $(j "$2")"; no "$1"; }; }
s front; is "the first page, with what Arch has too and what is here" '[(a["key"], a["here"]) for a in d["popular"][:2]]' "[('flatpak:org.gimp.GIMP arch:gimp', ''), ('flatpak:org.a.Player arch:player', 'flatpak')]"
is "only pictures from https" 'd["popular"][3]["icon"]' ""
touch "$T/off"; touch -d "2 days ago" "$T"/cache/ararya-shell/store/front.json; s front; is "without internet the last answer is kept" 'len(d["popular"])' 4; s kind game && no "shelf without internet" || ok "and a new shelf says so"; rm "$T/off"
s kind ../x && no "wrong shelf" || ok "only shelves that exist"
s search photoshop; is "a Windows program leads to what people use instead" '(d["apps"][0]["key"], bool(d["hint"]))' "('flatpak:org.gimp.GIMP arch:gimp', True)"
s search gimp; is "one app is one result, and libraries stay out" '[a["key"] for a in d["apps"]]' "['flatpak:org.gimp.GIMP arch:gimp']"
s search spotify; is "the AUR joins the app it belongs to" '[a["key"] for a in d["apps"]]' "['flatpak:com.spotify.Client aur:spotify']"; is "the last answer says it is the last" 'd["more"]' False
s app flatpak:org.gimp.GIMP; is "all about one app: Arch first, then Flathub" '[(x["from"], x["id"], x["download"]) for x in d["sources"]]' "[('arch', 'gimp', 1000), ('flatpak', 'org.gimp.GIMP', 10)]"
is "what a Flatpak may touch, in words" '[x["text"] for x in d["sources"][1]["may"]]' "['All your files', 'Runs programs outside its box', 'The internet']"
is "no markup, scripts or strange addresses from the web" '(d["about"], d["web"], d["shots"][0]["big"])' "('One & two\n\n•  three\nx', '', 'https://x.test/s.png')"
s app aur:spotify; is "an AUR package, out of date" '[(x["from"], x.get("old")) for x in d["sources"] if x["from"] == "aur"]' "[('aur', True)]"
for x in "arch:-x" "arch:a b" "flatpak:x" "pip:x" "flatpak:--user.a.b"; do s app "$x" && no "$x"; done; ok "names that are none are refused"
s mine; is "what is installed, by its name in the menu" '[(a["key"], a["name"], a["window"]) for a in d["apps"]]' "[('aur:mine-bin', 'mine-bin', False), ('flatpak:org.a.Player', 'Player', True), ('arch:player', 'The Player', True), ('arch:tool', 'tool', False)]"
s goes player; is "what leaves with it" '(d["goes"], d["size"], d["stays"])' "(['libplay'], 550, '')"
s goes tool; is "others need it" 'd["stays"]' "Other programs need it: player"
s goes sudo; is "what the computer needs stays" 'bool(d["stays"])' True; s goes kitty; is "also when it would go along" 'd["stays"]' "glibc would go with it, and this computer needs that"
: > "$T/did"; s drop pacman sudo && no "sudo removed"; s drop pacman kitty && no "glibc removed"; s drop pacman --nodeps && no option; [ ! -s "$T/did" ] && ok "and is not removed by the job either" || no did
s get arch gimp; s drop pacman player; s get flatpak org.gimp.GIMP; echo flathub > "$T/remotes"; s get flatpak org.gimp.GIMP; s drop flatpak org.a.Player
[ "$(cat "$T/did")" = "sudo pacman -S --needed -- gimp
sudo pacman -Rs --noconfirm -- player
flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
flatpak install -y flathub org.gimp.GIMP
flatpak install -y flathub org.gimp.GIMP
flatpak uninstall -y org.a.Player" ] && ok "installs and removes, and adds Flathub once" || { cat "$T/did"; no commands; }
mkdir -p "$HOME/.var/app/org.a.Player"; head -c 50000 /dev/zero > "$HOME/.var/app/org.a.Player/save"; s goes flatpak:org.a.Player; is "says what a Flatpak app saved" 'd["saved"] > 40000' True
: > "$T/did"; s drop flatpak org.a.Player all && grep -q "uninstall -y --delete-data org.a.Player" "$T/did" && ok "and takes it along when you want that" || no data
s bring aur spotify && no "aur by the assistant" || ok "the assistant cannot build from the AUR"
touch "$T/bad"; s get own donat && no "wrong checksum" || { [ -z "$(find "$T/my data" -type f)" ] && ok "Donat with a wrong checksum is not installed" || no leftover; }; rm "$T/bad"
if [ "$(uname -m)" = x86_64 ]; then
    s app own:donat; is "a page about it, pictures last" "([len(x[\"shots\"]) for x in l], d[\"sources\"][0][\"version\"], d[\"sources\"][0][\"have\"])" "([0, 3], '1.2.3', '')"; s get own donat || no donat; m="$T/my data/applications/donat.desktop"; [ "$("$T/my data/ararya/apps/donat/Donat")" = donat ] && grep -q '^Exec="/' "$m" && ok "Donat goes into the home folder and the menu"
    s mine; is "and is listed" '[a["name"] for a in d["apps"] if a["from"] == "own"]' "['Donat']"; s search donat; is "found by name" '(d["apps"][0]["key"], d["apps"][0]["here"])' "('own:donat', 'own')"
    s drop own donat && [ -z "$(find "$T/my data" -type f)" ] && ok "and leaves nothing behind" || no "drop donat"
    s app own:openklip; is "OpenKlip has a page without pictures, and says it has no license" '(len(l), d["shots"], d["free"], d["sources"][0]["version"])' "(1, [], False, '0.1.0')"
    s get own openklip || no openklip; m="$T/my data/applications/openklip.desktop"; [ -x "$T/my data/ararya/apps/openklip/OpenKlip" ] && [ "$(cat "$T/my data/ararya/apps/openklip/openklip.png")" = icon ] && grep -q '^Categories=AudioVideo;Video;$' "$m" && ok "it is installed with its icon, from the branch it has" || no "get openklip"
    s search clipper; is "and found by what it does" '(d["apps"][0]["key"], d["apps"][0]["here"])' "('own:openklip', 'own')"
    s fresh; is "nothing newer yet" '(d["apps"], d["trouble"])' "([], '')"; K="$T/my data/ararya/apps/openklip"
    touch "$T/newer"; s app own:openklip; is "what was kept a moment ago shows the version that is here" '(d["sources"][0]["version"], d["sources"][0]["newer"])' "('0.1.0', '')"
    s fresh; is "a new version is found at once" '[(a["id"], a["old"], a["new"]) for a in d["apps"]]' "[('openklip', '0.1.0', '0.2.0')]"
    s app own:openklip; is "and its page knows it too" '(d["sources"][0]["version"], d["sources"][0]["newer"])' "('0.1.0', '0.2.0')"
    mv "$K/openklip.version" "$T/kept"; s fresh; is "also for one that was installed before versions were written down" '[(a["old"], a["new"]) for a in d["apps"]]' "[('older', '0.2.0')]"; mv "$T/kept" "$K/openklip.version"
    touch "$T/off"; s fresh; is "without internet it says so" '(d["apps"], d["trouble"])' "([], 'GitHub did not answer about OpenKlip')"; rm "$T/off"
    ARARYA_JOB=1 python3 -I "$S/updates.py" install own > "$T/out" 2>&1 && [ "$("$K/OpenKlip")" = newer ] || no "update openklip"; s fresh; is "Ararya Updates installs it" 'd["apps"]' "[]"
    s mine; is "and the new version is written down" '[a["version"] for a in d["apps"] if a["from"] == "own"]' "['0.2.0']"
    cat > "$T/tray.py" <<'P'
import os, sys
from gi.repository import Gio, GLib
T, loop = os.environ["T"], GLib.MainLoop(); bus = Gio.bus_get_sync(Gio.BusType.SESSION)
X = Gio.DBusNodeInfo.new_for_xml('<node><interface name="org.kde.StatusNotifierItem"><property name="Menu" type="o" access="read"/></interface><interface name="com.canonical.dbusmenu"><method name="GetLayout"><arg type="i" direction="in"/><arg type="i" direction="in"/><arg type="as" direction="in"/><arg type="u" direction="out"/><arg type="(ia{sv}av)" direction="out"/></method><method name="Event"><arg type="i" direction="in"/><arg type="s" direction="in"/><arg type="v" direction="in"/><arg type="u" direction="in"/></method></interface></node>')
def did(c, who, path, face, what, args, call):
    if what == "GetLayout":
        kids = [GLib.Variant("(ia{sv}av)", (n, {"label": GLib.Variant("s", l), "enabled": GLib.Variant("b", on)}, [])) for n, l, on in ((4, "Jalankan sekarang", not os.path.exists(T + "/busy")), (7, "Keluar", True))]
        return call.return_value(GLib.Variant("(u(ia{sv}av))", (1, (0, {}, kids))))
    call.return_value(None); open(T + "/clicked", "w").write(str(args.unpack()[0])); GLib.timeout_add(100, loop.quit)
bus.register_object("/StatusNotifierItem", X.interfaces[0], None, lambda *a: GLib.Variant("o", "/MenuBar"), None); bus.register_object("/MenuBar", X.interfaces[1], did, None, None)
open(T + "/up", "w").write("x"); GLib.timeout_add_seconds(40, loop.quit); loop.run()
P
    if python3 -c 'from gi.repository import Gio' 2>/dev/null && command -v dbus-run-session > /dev/null; then
        cat > "$T/old.sh" <<'P'
set -e; K="$T/my data/ararya/apps/openklip"; cp "$K/OpenKlip" "$T/real"; cp "$(python3 -c 'import os,sys; print(os.path.realpath(sys.executable))')" "$K/OpenKlip"
q() { python3 -I "$S/store.py" "$@" | python3 -c "import json,sys; d=json.loads(sys.stdin.read().splitlines()[-1]); print($Q)"; }
PYTHONHOME=$(python3 -c 'import sys; print(sys.base_prefix)') "$K/OpenKlip" "$T/tray.py" & P=$!; for _ in $(seq 50); do [ -s "$T/up" ] && break; sleep .1; done
Q='d["old"]'; echo "same file: $(q fresh)"; cp "$T/real" "$K/new"; mv "$K/new" "$K/OpenKlip"
echo "replaced: $(q fresh)"; Q='(d["sources"][0]["stale"], d["sources"][0]["quits"])'; echo "page: $(q app own:openklip)"
touch "$T/busy"; Q='d.get("error")'; echo "busy: $(q leave openklip || true)"; [ -d /proc/$P ] && [ ! -e "$T/clicked" ]; rm "$T/busy"
Q='d.get("done")'; echo "left: $(q leave openklip)"; echo "clicked: $(cat "$T/clicked")"; Q='d["old"]'; echo "after: $(q fresh)"
P
        S="$S" T="$T" timeout 60 dbus-run-session -- bash "$T/old.sh" > "$T/out" 2>&1 || no "old version"
        [ "$(cat "$T/out")" = "same file: []
replaced: [{'id': 'openklip', 'name': 'OpenKlip', 'quits': True}]
page: (True, True)
busy: OpenKlip is working on something. Try again when it is done
left: True
clicked: 7
after: []" ] && ok "an app still open in its old version is found, left alone while it works, and quits through its own menu" || no "old version"
    fi
    printf '#!/bin/sh\necho itself\n' > "$K/OpenKlip"; s mine; is "an app that renewed itself gets no wrong number" '[a["version"] for a in d["apps"] if a["from"] == "own"]' "['']"
    s drop own openklip && [ -z "$(find "$T/my data" -type f)" ] && ok "and leaves nothing behind either" || no "drop openklip"
fi
