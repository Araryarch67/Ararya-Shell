#!/usr/bin/env bash
# The search for the fastest server, against small servers on this computer that are slow on purpose
set -uo pipefail
S=${SCRIPTS:-$HOME/.config/quickshell/scripts}; T=$(mktemp -d); bad=0
trap 'kill $W 2>/dev/null; rm -rf "$T"' EXIT
ok() { echo "ok   $1"; }; no() { echo "FAIL $1"; tail -5 "$T/out"; bad=1; }
cat > "$T/web.py" <<'P'
import http.server, json, sys, threading, time
from pathlib import Path
T = Path(sys.argv[1]); BODY = b"x" * 3_000_000
class H(http.server.BaseHTTPRequestHandler):
    def log_message(s, *a): pass
    def do_GET(s):
        me = s.server.server_address[0]; rate = json.loads((T / "rates").read_text()).get(me, 0)
        b = (T / "list").read_bytes() if s.path == "/list" else b"1700000000\n" if s.path.endswith("last-updated") else BODY
        if s.path != "/list" and not rate: s.send_error(404); return
        s.send_response(200); s.send_header("Content-Length", str(len(b))); s.end_headers()
        try:
            for i in range(0, len(b), 50000):
                s.wfile.write(b[i:i + 50000])
                if s.path != "/list": time.sleep(50000 / rate)
        except OSError: pass
l = [http.server.ThreadingHTTPServer((f"127.0.0.{n}", int(sys.argv[2])), H) for n in (1, 2, 3, 4)]
for x in l: threading.Thread(target=x.serve_forever, daemon=True).start()
(T / "up").touch(); time.sleep(600)
P
P=$((20000 + RANDOM % 20000)); python3 "$T/web.py" "$T" $P & W=$!
for _ in $(seq 50); do [ -e "$T/up" ] && break; sleep .1; done
m() { env ARARYA_AT="$T/at" ARARYA_LISTS="http://127.0.0.1:$P/list" ARARYA_ROOT=env XDG_STATE_HOME="$T/state" python3 -I "$S/mirrors.py" "$@" > "$T/out" 2>&1; }
last() { python3 -Ic "import json,sys; d=json.loads(open(sys.argv[1]).read().splitlines()[-1]); r=($1); assert r, d" "$T/out" 2>/dev/null; }
rates() { echo "{\"127.0.0.1\": $1, \"127.0.0.2\": $2, \"127.0.0.3\": $3}" > "$T/rates"; }

mkdir -p "$T/at/etc/pacman.d"; printf 'ID=arch\nNAME="Arch Linux"\n' > "$T/at/etc/os-release"; L=$T/at/etc/pacman.d/mirrorlist
printf 'Server = http://127.0.0.1:%s/a/$repo/os/$arch\nServer = http://127.0.0.9:1/old/$repo/os/$arch\n' $P > "$L"; cp "$L" "$T/first"
python3 - "$T/list" $P <<'P'
import json, sys
m = lambda n, **k: {"url": f"http://127.0.0.{n}:{sys.argv[2]}/a/", "protocol": "http", "active": True, "completion_pct": 1.0, "delay": 60} | k
json.dump({"urls": [m(1), m(2), m(3), m(4, delay=900000)]}, open(sys.argv[1], "w"))
P
rates 1000000 4000000 2000000; m find; last 'd["done"]["faster"] and "127.0.0.2" in d["done"]["best"] and d["done"]["speed"] > 2 * d["done"]["before"]' && ok "finds the one that is faster" || no "find"
grep -q '127.0.0.4' "$T/out" && no "one that is days behind is left out" || ok "one that is days behind is left out"
cmp -s "$L" "$T/first" && ok "measuring changes nothing" || no "measuring changed the list"
m use "http://127.0.0.2:$P/a/"; [ "$(grep -c ^Server "$L")" = 3 ] && grep -m1 ^Server "$L" | grep -q 127.0.0.2 && ok "puts it first, the others stay behind it" || no "use"
rates 1000000 4000000 4100000; m find; last 'not d["done"]["faster"] and "127.0.0.2" in d["done"]["best"]' && ok "stays when another is no real gain" || no "a small gain"
rates 1000000 4000000 500000; m find; last 'not d["done"]["faster"] and "127.0.0.2" in d["done"]["best"]' && ok "stays when all others are slower" || no "slower ones"
m back; cmp -s "$L" "$T/first" && ok "goes back to the list from before" || no "back"
rates 0 800000 500000; m find; last 'd["done"]["faster"] and d["done"]["before"] == 0' && ok "leaves one that no longer works" || no "a dead one"
for u in 'http://a/$(id)' 'file:///etc/passwd' $'http://a/\nServer = b' 'http://a/../b'; do m use "$u" && no "refuses $u"; done; cmp -s "$L" "$T/first" && ok "takes only addresses of servers" || no "a strange address"

printf 'ID=alpine\n' > "$T/at/etc/os-release"; mkdir -p "$T/at/etc/apk"; A=$T/at/etc/apk/repositories; printf 'http://127.0.0.1:%s/alpine/v3.23/main\nhttp://127.0.0.1:%s/alpine/v3.23/community\n#http://127.0.0.1:%s/alpine/edge/testing\n' $P $P $P > "$A"
m use "http://127.0.0.2:$P/alpine"; [ "$(grep -c "^http://127.0.0.2:$P/alpine/v3.23/" "$A")" = 2 ] && ok "Alpine: main and community" || no "Alpine"
printf 'ID=ubuntu\nVERSION_CODENAME=x\n' > "$T/at/etc/os-release"; mkdir -p "$T/at/etc/apt/sources.list.d"; U=$T/at/etc/apt/sources.list.d/ubuntu.sources; printf 'Types: deb\nURIs: http://archive.ubuntu.com/ubuntu/\nSuites: x x-updates\n\nTypes: deb\nURIs: http://security.ubuntu.com/ubuntu/\nSuites: x-security\n' > "$U"
m use "http://127.0.0.2:$P/ubuntu/"; grep -q "^URIs: http://127.0.0.2:$P/ubuntu/$" "$U" && grep -q '^URIs: http://security.ubuntu.com/ubuntu/$' "$U" && ok "Ubuntu: security updates stay where they come first" || no "Ubuntu"
printf 'ID=void\n' > "$T/at/etc/os-release"; mkdir -p "$T/at/usr/share/xbps.d"; echo 'repository=https://repo-default.voidlinux.org/current' > "$T/at/usr/share/xbps.d/00-repository-main.conf"
m use "http://127.0.0.2:$P/void/"; [ "$(cat "$T/at/etc/xbps.d/00-repository-main.conf")" = "repository=http://127.0.0.2:$P/void/current" ] && ok "Void: a file of its own, the one of the package stays" || no "Void"
printf 'ID=debian\nNAME="Debian GNU/Linux"\n' > "$T/at/etc/os-release"; m state; last 'not d["able"] and "by itself" in d["note"]' && ok "says so where nothing is to choose" || no "Debian"
exit $bad
