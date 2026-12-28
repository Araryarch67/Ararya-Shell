#!/usr/bin/env bash
# The setup and `ararya doctor fix` on a computer that was only just installed. sudo, pacman and systemctl are played by scripts here.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd); [ -e "$here/install.sh" ] || here=/usr/share/ararya-shell
real=$HOME; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
ok() { echo "ok   $1"; }; no() { echo "FAIL $1"; [ ! -e "$T/out" ] || tail -25 "$T/out"; exit 1; }
[ -d /run/systemd/system ] || { echo "skip  no systemd runs here"; exit 0; }
export ARARYA_SDDM=$T/sys XDG_RUNTIME_DIR=$T/run ARARYA_SOURCE=$here W=$T/world; unset HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY DISPLAY; export DBUS_SESSION_BUS_ADDRESS=unix:path=/nowhere
mkdir -p "$T/bin" "$T/run"
printf "#!/bin/sh\n" > "$T/bin/sddm"
for c in busctl gsettings hyprctl pkill kitty qs quickshell pw-dump dbus-send notify-send mkinitcpio; do printf '#!/bin/sh\nexit 0\n' > "$T/bin/$c"; done
cat > "$T/bin/sudo" <<'S'
#!/bin/bash
echo "sudo $*" >> "$W/log"
while [[ ${1:-} = -* ]]; do [ "$1" != -v ] || exit 0; shift; done
# what sudo would run as root stays inside the play
[ "${1:-}" != bash ] || { s=$3; case $s in *zram-generator*) touch "$W/swap"; pacman -S zram-generator; exit;; *pacman*db.lck*|*/etc/*) exit 0;; esac; }
exec "$@"
S
cat > "$T/bin/pacman" <<'S'
#!/bin/bash
case ${1:-} in
-Q) [ -n "${2:-}" ] && { grep "^$2 " "$W/pkgs"; exit; }; cat "$W/pkgs";;
-S*) shift; for p in "$@"; do [[ $p = -* ]] || echo "$p 1-1" >> "$W/pkgs"; done;;
*) exit 1;;
esac
S
cat > "$T/bin/systemctl" <<'S'
#!/bin/bash
[ "${1:-}" != --user ] || exit 0
w=$1; shift; [[ " $* " != *" -q "* ]] || exec > /dev/null; u=(); for x in "$@"; do [[ $x = -* ]] || u+=("${x%.service}"); done
case $w in
is-active) grep -qx "${u[0]}" "$W/on" && echo active || { echo inactive; exit 3; };;
is-enabled) grep -qx "${u[0]}" "$W/on" && echo enabled || { echo disabled; exit 1; };;
get-default) cat "$W/target" 2>/dev/null || echo graphical.target;;
set-default) echo "${u[0]}" > "$W/target";;
enable|start) printf '%s\n' "${u[@]}" >> "$W/on";;
disable) for x in "${u[@]}"; do sed -i "/^$x\$/d" "$W/on"; done;;
esac
S
printf '#!/bin/bash\ncase $1 in show) [ -e "$W/ntp" ] && echo yes || echo no;; set-ntp) touch "$W/ntp";; esac\n' > "$T/bin/timedatectl"
chmod +x "$T"/bin/*; export PATH=$T/bin:$PATH
# the theme is there already, so nothing is downloaded
theme() { python3 - "$XDG_DATA_HOME/ararya/qylock" "$here/config/quickshell/scripts/qylock.py" <<'P'
import hashlib, json, re, sys
from pathlib import Path
q, s = Path(sys.argv[1]), Path(sys.argv[2]).read_text(); n = re.search(r'FIRST = "(.*?)"', s)[1]; b = b"import QtQuick\nItem {}\n"
(q / "themes" / n).mkdir(parents=True, exist_ok=True); (q / "themes" / n / "Main.qml").write_bytes(b)
(q / f"tree-{re.search(r'COMMIT = .(.{10})', s)[1]}.json").write_text(json.dumps({f"themes/{n}/Main.qml": [hashlib.sha1(b"blob %d\0" % len(b) + b).hexdigest(), len(b)]}))
P
}
home() { export HOME=$T/$1; export XDG_CONFIG_HOME=$HOME/.config XDG_STATE_HOME=$HOME/.local/state XDG_DATA_HOME=$HOME/.local/share XDG_CACHE_HOME=$HOME/.cache; mkdir -p "$HOME/.local/share/fonts"
    for f in "$real"/.local/share/fonts/SpaceGrotesk*; do [ ! -e "$f" ] || cp "$f" "$HOME/.local/share/fonts/"; done
    rm -rf "$W"; mkdir "$W"; : > "$W/on"; : > "$W/log"; echo "linux 1-1" > "$W/pkgs"; rm -rf "$T/sys"; theme; }
look() { python3 -I "$here/config/quickshell/scripts/checkup.py" "$@"; }
setup() { env ARARYA_SETUP=1 bash "$here/install.sh" --no-packages "$@" < /dev/null > "$T/out" 2>&1; }

home one; [ -n "$(look care)" ] && ok "a new computer has something to turn on" || no "nothing to do"
setup || no "setup"
! grep -qE "enable|set-ntp|pacman" "$W/log" && grep -q "doctor fix" "$T/out" && ok "without a yes it only says so" || no "changed something without a yes"
setup --ready || no "setup --ready"
[ -z "$(look care)" ] && ok "--ready turns everything on" || { look care; no "still off"; }
[ -z "$(look needs)" ] && ok "and installs what the check-up misses" || { look needs; no "still missing"; }
grep -q "checks are fine" "$T/out" && ok "it ends with the check-up" || no "no check-up"
cp "$W/log" "$T/before"; setup --ready || no "setup again"
! diff "$T/before" "$W/log" | grep -qE "enable|set-ntp|-S " && ok "a second time changes nothing" || no "did it all again"
home two; setup || no "setup"
"$HOME/.local/bin/ararya" doctor fix < /dev/null > "$T/out" 2>&1 && no "doctor fix did not ask" || ok "doctor fix asks before it repairs"
"$HOME/.local/bin/ararya" doctor fix --yes < /dev/null > "$T/out" 2>&1 || true
[ -z "$(look care)$(look needs)" ] && ok "doctor fix --yes repairs it" || { look care; look needs; no "not repaired"; }
sddm() { grep -qx sddm "$W/on"; }
home five; mkdir -p "$ARARYA_SDDM/etc"; printf '[Theme]\nCurrent=mine\n' > "$ARARYA_SDDM/etc/sddm.conf"; setup --ready || no "setup"
sddm && [ ! -d "$ARARYA_SDDM/usr/share/sddm/themes" ] && grep -qx Current=mine "$ARARYA_SDDM/etc/sddm.conf" && ok "a theme of your own for the login screen stays" || no "replaced the theme"
rm "$ARARYA_SDDM/etc/sddm.conf"; : > "$W/on"; setup --ready || no "setup"
n=$(sed -n 's/^Current=//p' "$ARARYA_SDDM/etc/sddm.conf.d/theme.conf"); [ -n "$n" ] && [ -s "$ARARYA_SDDM/usr/share/sddm/themes/$n/Main.qml" ] && ok "a new login screen comes with a theme" || no "no theme"
home three; setup --ready || no "setup"
sddm && grep -q "set-default graphical.target" "$W/log" && ! grep -qE "enable --now sddm|start sddm" "$W/log" && ok "the login screen opens at the next start, not now" || no "no login screen"
home three; printf 'sddm\ndisplay-manager\n' > "$W/on"; echo multi-user.target > "$W/target"; echo "sddm 1-1" >> "$W/pkgs"; setup --ready || no "setup"
[ "$(cat "$W/target")" = graphical.target ] && ok "a login screen that is on but never opens is repaired" || no "still starts as text"
rm "$W/target"; home five; printf 'alias a=b\nPS1=mine\n' > "$HOME/.bashrc"; setup || no "setup"
! grep -q kitty "$HOME/.bashrc" && ok "a prompt of your own stays" || no "took over the prompt"
home six; [ ! -e /etc/skel/.bashrc ] || cp /etc/skel/.bashrc "$HOME/"; setup || no "setup"
grep -q "kitty/shell.sh" "$HOME/.bashrc" && [ -s "$XDG_CONFIG_HOME/kitty/shell.sh" ] && [ -s "$XDG_CONFIG_HOME/starship.toml" ] && bash -n "$HOME/.bashrc" && ok "the terminal has a prompt" || no "no prompt"
sed -i /kitty/d "$HOME/.bashrc"; echo "# mine" >> "$XDG_CONFIG_HOME/starship.toml"; setup || no "setup"
! grep -q kitty "$HOME/.bashrc" && grep -qx "# mine" "$XDG_CONFIG_HOME/starship.toml" && ok "what you delete or change there stays" || no "prompt came back"
home three; echo greetd > "$W/on"; setup --ready || no "setup"
! sddm && ok "another login screen stays" || no "two login screens"
home three; echo '[ "$(tty)" != /dev/tty1 ] || exec start-hyprland' > "$HOME/.zprofile"; setup --ready || no "setup"
! sddm && ok "so does Hyprland from the console" || no "took over the console"
home three; echo systemd-networkd > "$W/on"; setup --ready || no "setup"
grep -qx systemd-networkd "$W/on" && ! grep -qx NetworkManager "$W/on" && ok "a connection that works another way stays" || no "cut the network"

# only install.sh, as curl brings it: it gets the rest by itself
home four; mkdir "$T/repo" "$T/alone"; cp -r "$here"/{install.sh,config,data,qtstyle,tools} "$T/repo/"; cp "$here/install.sh" "$T/alone/"
g() { git -C "$T/repo" -c user.name=t -c user.email=t@t "$@" > /dev/null; }
git init -q "$T/repo"; g add -A; g commit -qm one; g tag v1.9.0; echo 1.10.0 > "$T/repo/config/quickshell/VERSION"; g commit -qam two; g tag v1.10.0; echo 2 > "$T/repo/config/quickshell/VERSION"; g commit -qam three
export ARARYA_REPO=$T/repo
printf '#!/bin/bash\n[ "${1:-}" = -T ] || exit 0\n' > "$T/bin/pacman"
cat "$T/alone/install.sh" | bash -s -- --no-packages --theme nord --plain-firefox > "$T/out" 2>&1 || no "from a pipe"
[ "$(cat "$XDG_CONFIG_HOME/quickshell/VERSION")" = 1.10.0 ] && ok "from curl it takes the newest release" || no "version"
python3 -Ic 'import json,sys; d=json.load(open(sys.argv[1])); sys.exit(not (d["palette"]=="nord" and d["firefox"] is False))' "$XDG_CONFIG_HOME/quickshell/settings.json" && ok "with the colors that were asked for" || no "settings"
bash "$T/alone/install.sh" --theme nonsense > "$T/out" 2>&1 && no "took a theme that is not there" || ok "a wrong theme stops it"
