#!/usr/bin/env bash
# The setup and `ararya doctor fix` on a computer that was only just installed. sudo, pacman and systemctl are played by scripts here.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd); [ -e "$here/install.sh" ] || here=/usr/share/ararya-shell
real=$HOME; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
ok() { echo "ok   $1"; }; no() { echo "FAIL $1"; [ ! -e "$T/out" ] || tail -25 "$T/out"; exit 1; }
[ -d /run/systemd/system ] || { echo "skip  no systemd runs here"; exit 0; }
export XDG_RUNTIME_DIR=$T/run ARARYA_SOURCE=$here W=$T/world; unset HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY DISPLAY; export DBUS_SESSION_BUS_ADDRESS=unix:path=/nowhere
mkdir -p "$T/bin" "$T/run"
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
w=$1; shift; u=(); for x in "$@"; do [[ $x = -* ]] || u+=("${x%.service}"); done
case $w in
is-active) grep -qx "${u[0]}" "$W/on" && echo active || { echo inactive; exit 3; };;
is-enabled) grep -qx "${u[0]}" "$W/on" && echo enabled || { echo disabled; exit 1; };;
enable|start) printf '%s\n' "${u[@]}" >> "$W/on";;
disable) for x in "${u[@]}"; do sed -i "/^$x\$/d" "$W/on"; done;;
esac
S
printf '#!/bin/bash\ncase $1 in show) [ -e "$W/ntp" ] && echo yes || echo no;; set-ntp) touch "$W/ntp";; esac\n' > "$T/bin/timedatectl"
chmod +x "$T"/bin/*; export PATH=$T/bin:$PATH
home() { export HOME=$T/$1; export XDG_CONFIG_HOME=$HOME/.config XDG_STATE_HOME=$HOME/.local/state XDG_DATA_HOME=$HOME/.local/share XDG_CACHE_HOME=$HOME/.cache; mkdir -p "$HOME/.local/share/fonts"
    for f in "$real"/.local/share/fonts/SpaceGrotesk*; do [ ! -e "$f" ] || cp "$f" "$HOME/.local/share/fonts/"; done
    rm -rf "$W"; mkdir "$W"; : > "$W/on"; : > "$W/log"; echo "linux 1-1" > "$W/pkgs"; }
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
home three; echo systemd-networkd > "$W/on"; setup --ready || no "setup"
grep -qx systemd-networkd "$W/on" && ! grep -qx NetworkManager "$W/on" && ok "a connection that works another way stays" || no "cut the network"
