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
b leave >/dev/null; echo "wrong horse" | b setup T-1 | grep -q "does not open" && [ ! -e "$HOME/.config/ararya/backup.key" ] && ok "wrong password refused" || no "wrong"
echo "correct horse" | b setup T-1 | grep -q '"old": true' && [ "$(b state | val 'len(d["items"])')" = 1 ] && ok "opens old backups again" || no "reopen"

echo "== phone"
# into a file: KDE Connect outlives the question and would keep a pipe open
QT_QPA_PLATFORM=offscreen timeout 40 dbus-run-session -- sh -c 'python3 -I "$1" list; python3 -I "$1" off' sh "$S/phone.py" > "$T/phone" 2>/dev/null </dev/null || true
cat "$T/phone"; grep -q '"list": \[\]' "$T/phone" && ok "KDE Connect answers" || no "phone"

echo "== check-up"
python3 -I "$S/checkup.py" look > "$T/look"; python3 -c "import json,sys; r=[json.loads(l) for l in open(sys.argv[1])]; assert r[-1].get('done') and len(r) > 15; b=[x for x in r if 'Could not be checked' in x.get('note','')]; assert not b, b" "$T/look" && ok "every check answers" || no "check-up"

echo "== broken settings"
q=$XDG_CONFIG_HOME/quickshell; mkdir -p "$q" "$T/run"; printf '#!/bin/sh\nexit 0\n' | tee "$T/bin/qs" > "$T/bin/notify-send"; chmod +x "$T/bin/qs" "$T/bin/notify-send"
echo '{"a": 1}' > "$q/settings.json"; XDG_RUNTIME_DIR=$T/run sh "$S/run.sh"; echo '{"a":' > "$q/settings.json"; XDG_RUNTIME_DIR=$T/run sh "$S/run.sh"
grep -q '"a": 1' "$q/settings.json" && [ -e "$q/settings.json.broken" ] && ok "the last good ones come back" || no "settings"

echo "== Gemini for Firefox"
A=$S/../assets/firefox-gemini
python3 -c 'import json,sys,os; m=json.load(open(sys.argv[1]+"/manifest.json")); sys.exit(not all(os.path.exists(sys.argv[1]+"/"+f) for f in [m["sidebar_action"]["default_panel"], m["browser_action"]["default_icon"], *m["background"]["scripts"]]))' "$A" && ok "its files are there" || no "manifest"
python3 -I "$S/firefox.py" state | grep -q '"gemini"' && ok "Settings can ask for it" || no "state"
