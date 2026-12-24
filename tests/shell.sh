#!/usr/bin/env bash
# Starts the shell in a compositor without a screen and opens every window. Fails on any QML error.
set -uo pipefail
export XDG_RUNTIME_DIR=$(mktemp -d) WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 QT_QUICK_BACKEND=software QT_QPA_PLATFORM=wayland LIBGL_ALWAYS_SOFTWARE=1; chmod 700 "$XDG_RUNTIME_DIR"
mkdir -p /tmp/shots; log=/tmp/shots/qs.log
Hyprland --verify-config -c ~/.config/hypr/hyprland.lua 2>&1 | tail -5 | tee /tmp/shots/hyprland.txt
grep -qi "config ok" /tmp/shots/hyprland.txt || { echo "FAIL Hyprland does not accept the config"; exit 1; }
cat > /tmp/shots/in.sh <<'X'
export WAYLAND_DISPLAY=$(ls "$XDG_RUNTIME_DIR" | grep -m1 '^wayland-[0-9]*$')
qs > /tmp/shots/qs.log 2>&1 & p=$!
for _ in $(seq 60); do grep -q "Configuration Loaded" /tmp/shots/qs.log && break; sleep 1; done; sleep 4
for t in settings disks updates monitor dev emulator arcade backup phone dashboard launcher clipboard session displays; do
    qs ipc call $t toggle || echo "FAIL $t does not answer" >> /tmp/shots/qs.log
    sleep 2.5; grim /tmp/shots/$t.png; kill -0 $p 2>/dev/null || { echo "FAIL died at $t" >> /tmp/shots/qs.log; break; }
    qs ipc call $t toggle; sleep .5
done
kill $p; swaymsg exit
X
printf 'output HEADLESS-1 resolution 1600x1000\nfor_window [title="Ararya.*"] floating enable\nexec bash /tmp/shots/in.sh\n' > /tmp/shots/sway
timeout 180 dbus-run-session -- sway -c /tmp/shots/sway > /tmp/shots/sway.log 2>&1
grep -q "Configuration Loaded" $log || { echo "FAIL the shell did not start"; tail -40 $log; tail -20 /tmp/shots/sway.log; exit 1; }
if grep -E "^FAIL|ReferenceError|TypeError|is not a type|is not installed|Cannot assign|Syntax error|SyntaxError" $log; then exit 1; fi
echo "ok   the shell starts and every window opens"; grep -E "WARN|ERROR" $log | sort | uniq -c | sort -rn | head -20
