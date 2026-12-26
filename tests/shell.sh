#!/usr/bin/env bash
# Starts the shell in a compositor without a screen and opens every window. Fails on any QML error.
set -uo pipefail
export XDG_RUNTIME_DIR=$(mktemp -d) WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 QT_QUICK_BACKEND=software QT_QPA_PLATFORM=wayland LIBGL_ALWAYS_SOFTWARE=1; chmod 700 "$XDG_RUNTIME_DIR"
mkdir -p /tmp/shots; log=/tmp/shots/qs.log
# Hyprland 0.57 crashes when its checker cleans up a config with timers, so the check goes without them
hypr=${HYPR:-$HOME/.config/hypr}
{ echo 'hl.timer = function() return setmetatable({}, { __index = function() return function() end end }) end'; cat "$hypr/hyprland.lua"; } > "$hypr/check.lua"
Hyprland --verify-config -c "$hypr/check.lua" 2>&1 | tail -5 | tee /tmp/shots/hyprland.txt; rm "$hypr/check.lua"
grep -qi "config ok" /tmp/shots/hyprland.txt || { echo "FAIL Hyprland does not accept the config"; exit 1; }
cat > /tmp/shots/in.sh <<'X'
export WAYLAND_DISPLAY=$(ls "$XDG_RUNTIME_DIR" | grep -m1 '^wayland-[0-9]*$')
qs > /tmp/shots/qs.log 2>&1 & p=$!
for _ in $(seq 60); do grep -q "Configuration Loaded" /tmp/shots/qs.log && break; sleep 1; done; sleep 4
for t in quick theme settings hub store fonts game disks updates monitor dev assist emulator arcade backup phone notifs dashboard launcher clipboard session displays; do
    qs ipc call $t toggle || echo "FAIL $t does not answer" >> /tmp/shots/qs.log
    sleep 2.5; grim /tmp/shots/$t.png; kill -0 $p 2>/dev/null || { echo "FAIL died at $t" >> /tmp/shots/qs.log; break; }
    qs ipc call $t toggle; sleep .5
done
for t in startup printers folders network bluetooth sound displays drivers checkup shortcuts look; do qs ipc call settings open $t; sleep 1.5; grim /tmp/shots/settings-$t.png; done; qs ipc call settings toggle; sleep .5
qs ipc call panel toggle window; sleep 2; grim /tmp/shots/window.png; qs ipc call panel toggle window; sleep .5
qs ipc call look file "$HOME/.config/hypr/hyprland.lua"; sleep 2; grim /tmp/shots/look.png; qs ipc call look close; qs ipc call usb toggle; sleep 1.5; grim /tmp/shots/usb.png; qs ipc call usb toggle
qs ipc call launcher emoji; sleep 2; grim /tmp/shots/emoji.png; qs ipc call launcher emoji
mkdir -p /tmp/shots/ask; echo '{"windows":[{"id":1,"app":"kitty","title":"one","address":"1"}],"screens":[{"name":"HEADLESS-1","x":0,"y":0,"w":1600,"h":1000}],"spaces":[],"remember":false}' > /tmp/shots/ask/ask.json
[ "$(qs ipc call share ask /tmp/shots/ask $$)" = ok ] || echo "FAIL share does not ask" >> /tmp/shots/qs.log
sleep 2; grim /tmp/shots/share.png
kill $p; swaymsg exit
X
printf 'output HEADLESS-1 resolution 1600x1000\nfor_window [title="Ararya.*"] floating enable\nexec bash /tmp/shots/in.sh\n' > /tmp/shots/sway
timeout 240 dbus-run-session -- sway -c /tmp/shots/sway > /tmp/shots/sway.log 2>&1
grep -q "Configuration Loaded" $log || { echo "FAIL the shell did not start"; tail -40 $log; tail -20 /tmp/shots/sway.log; exit 1; }
if grep -E "^FAIL|ReferenceError|TypeError|is not a type|is not installed|Cannot assign|Syntax error|SyntaxError" $log; then exit 1; fi
echo "ok   the shell starts and every window opens"; grep -E "WARN|ERROR" $log | sort | uniq -c | sort -rn | head -20
