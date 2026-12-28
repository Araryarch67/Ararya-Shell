#!/usr/bin/env bash
# The command `ararya`: backup, defaults and back again, in a home of its own. Nothing of the real desktop is touched.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd); [ -e "$here/install.sh" ] || here=/usr/share/ararya-shell
real=$HOME; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export HOME=$T/home XDG_CONFIG_HOME=$T/home/.config XDG_STATE_HOME=$T/home/.local/state XDG_DATA_HOME=$T/home/.local/share XDG_CACHE_HOME=$T/home/.cache XDG_RUNTIME_DIR=$T/run ARARYA_SOURCE=$here
unset HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY DISPLAY; export DBUS_SESSION_BUS_ADDRESS=unix:path=/nowhere
mkdir -p "$T/bin" "$T/run" "$HOME/.local/share/fonts"
for c in systemctl busctl gsettings hyprctl pkill kitty qs quickshell pw-dump dbus-send notify-send; do printf '#!/bin/sh\nexit 0\n' > "$T/bin/$c"; done; chmod +x "$T"/bin/*; export PATH=$T/bin:$PATH
for f in "$real"/.local/share/fonts/SpaceGrotesk*; do [ ! -e "$f" ] || cp "$f" "$HOME/.local/share/fonts/"; done
ok() { echo "ok   $1"; }; no() { echo "FAIL $1"; exit 1; }
c=$XDG_CONFIG_HOME; a() { "$HOME/.local/bin/ararya" "$@" < /dev/null; }

ARARYA_UPDATE=1 bash "$here/install.sh" --no-packages > "$T/log" 2>&1 || { tail -20 "$T/log"; no "install"; }
[ "$(a version)" = "Ararya Shell $(cat "$here/config/quickshell/VERSION")" ] && ok "the command is there" || no "version"
a nonsense >/dev/null 2>&1 && no "unknown command" || ok "an unknown command says so"
snap() { (cd "$HOME" && find .config .local/share/applications .local/state -type f ! -name '*.good' ! -path '*__pycache__*' -exec sha256sum {} + | sort -k2); }
snap > "$T/fresh"
# a home that was lived in
python3 -c 'import json,sys; f=sys.argv[1]; d=json.load(open(f)); d.update(palette="gruvbox-dark", bar="mine"); json.dump(d, open(f,"w"))' "$c/quickshell/settings.json"
echo "-- mine" >> "$c/hypr/hyprland.lua"; echo "return {}" > "$c/hypr/gui-data.lua"; echo "// mine" >> "$c/quickshell/shell.qml"; echo "own" > "$c/hypr/own.lua"; echo '{"best": 9}' > "$XDG_STATE_HOME/ararya/score.json"; echo "key" > "$XDG_STATE_HOME/ararya/gemini.key"
mkdir -p "$c/ararya" "$HOME/VMs"; echo secret > "$c/ararya/backup.key"; echo disk > "$HOME/VMs/disk"; echo hello > "$HOME/note"
snap > "$T/lived"
a backup > "$T/out"; grep -q "ararya restore last" "$T/out" && [ "$(stat -c %a "$HOME"/.local/share/ararya/settings/*.gz)" = 600 ] && ok "backup" || no "backup"
tar tzf "$HOME"/.local/share/ararya/settings/*.gz | grep -qE "gemini.key|backup.key" && no "a key is in the backup" || ok "no keys in it"
a restore > "$T/out" 2>&1 && no "it did not ask" || { snap | cmp -s - "$T/lived" && ok "without a yes nothing changes" || no "changed without a yes"; }
printf '#!/bin/sh\nexit 1\n' > "$T/broken.sh"; mkdir "$T/broken"; cp "$T/broken.sh" "$T/broken/install.sh"
ARARYA_SOURCE=$T/broken a restore --yes > "$T/out" 2>&1 && no "a broken installer went unnoticed" || { snap | cmp -s - "$T/lived" && ok "a broken installer leaves everything as it was" || { snap | diff - "$T/lived" | head; no "lost something"; }; }
a restore --yes > "$T/out" 2>&1 || { tail -20 "$T/out"; no "restore"; }
[ ! -e "$c/hypr/gui-data.lua" ] && [ ! -e "$XDG_STATE_HOME/ararya/score.json" ] && ! grep -q mine "$c/hypr/hyprland.lua" "$c/quickshell/shell.qml" "$c/quickshell/settings.json" && ok "defaults again" || no "something is left"
[ "$(cat "$HOME/note")$(cat "$HOME/VMs/disk")$(cat "$c/ararya/backup.key")$(cat "$XDG_STATE_HOME/ararya/gemini.key")$(cat "$c/hypr/own.lua")" = hellodisksecretkeyown ] && ok "your own files stay" || no "own files"
snap | grep -v "own.lua\|\.key\|/installed\|backup-" | awk '{print $2}' > "$T/n"; grep -v "/installed" "$T/fresh" | awk '{print $2}' | diff - "$T/n" && ok "the same files as a new one" || no "files differ"
a restore last --yes > "$T/out" 2>&1 || { tail "$T/out"; no "back"; }
grep -q -- "-- mine" "$c/hypr/hyprland.lua" && grep -q '"mine"' "$c/quickshell/settings.json" && grep -q best "$XDG_STATE_HOME/ararya/score.json" && [ -e "$c/hypr/gui-data.lua" ] && ok "and back to how you had it" || no "not back"
[ "$(a backups | wc -l)" -ge 3 ] && ok "every step kept a backup" || no "backups"
mkdir "$T/evil"; echo x > "$T/evil/x"; tar czf "$T/evil.tar.gz" -C "$T/evil" --transform 's,^x,.bashrc,' x; a restore "$T/evil.tar.gz" --yes > "$T/out" 2>&1 && no "took a strange file" || { ! grep -qx x "$HOME/.bashrc" && ok "refuses a file that is no backup" || no "wrote .bashrc"; }
a install > "$T/out" 2>&1 && grep -q '"mine"' "$c/quickshell/settings.json" && ok "install keeps settings" || { tail "$T/out"; no "install again"; }
echo '[{"tag_name":"v0.9.0"}]' > "$T/rel"; ARARYA_RELEASES=file://$T/rel a update > "$T/out"; grep -q "newest one" "$T/out" && ok "update knows when there is nothing" || no "update"
git init -q "$T/new" && cp -r "$here"/{install.sh,config,data,qtstyle,tools} "$T/new/" && echo 99.0.0 > "$T/new/config/quickshell/VERSION" && git -C "$T/new" add -A && git -C "$T/new" -c user.name=t -c user.email=t@t commit -qm x && git -C "$T/new" tag v99.0.0
echo '[{"tag_name":"v99.0.0"}]' > "$T/rel"; ARARYA_REPO=file://$T/new ARARYA_INSTALL_ARGS=--no-packages ARARYA_RELEASES=file://$T/rel a update > "$T/out" 2>&1 && [ "$(a version)" = "Ararya Shell 99.0.0" ] && grep -q '"mine"' "$c/quickshell/settings.json" && ok "update to a new one" || { tail "$T/out"; no "update to a new one"; }
