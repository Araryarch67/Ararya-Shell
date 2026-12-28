#!/usr/bin/env bash
# Force close: a frozen program, one that waits in a driver, and the desktop itself. With a made-up hyprctl, no window is touched
set -uo pipefail
S=$(realpath "${SCRIPTS:-$HOME/.config/quickshell/scripts}"); T=$(mktemp -d); trap 'kill -9 $(cat "$T"/pid* 2>/dev/null) 2>/dev/null; rm -rf "$T"' EXIT; bad=0; mkdir "$T/bin"
ok() { echo "ok   $1"; }; no() { echo "FAIL $1"; cat "$T/did"; bad=1; }
cat > "$T/bin/hyprctl" <<X
#!/bin/sh
case \$1 in activewindow) cat "$T/win";; clients) echo "[\$(cat "$T/win")]";; *) echo "\$*" >> "$T/did";; esac
X
printf '#!/bin/sh\necho "told: $*" >> "%s"\n' "$T/did" > "$T/bin/notify-send"; chmod +x "$T/bin/"*; export PATH=$T/bin:$PATH
win() { echo "{\"address\":\"0xabc\",\"pid\":$1,\"class\":\"game\",\"title\":\"A game\"}" > "$T/win"; : > "$T/did"; }
frozen() { setsid sh -c 'trap "" TERM; echo $$ > "$1"; while :; do sleep 1; done' sh "$T/pid$1" & sleep .3; kill -STOP "$(cat "$T/pid$1")"; win "$(cat "$T/pid$1")"; }
frozen 1; python3 -I "$S/forceclose.py"; r=$?; [ $r = 0 ] && ! grep -q '^State:.*[RSTD] ' "/proc/$(cat "$T/pid1")/status" 2>/dev/null && [ ! -s "$T/did" ] && ok "a frozen app is gone" || no "frozen ($r)"
frozen 2; python3 -I "$S/forceclose.py" 0xabc; [ $? = 0 ] && ok "by its address" || no "address"
frozen 3; python3 -I "$S/forceclose.py" 0xother; [ $? = 1 ] && kill -0 "$(cat "$T/pid3")" && ok "another address closes nothing" || no "other"
# one the kernel does not let go
P=$T/proc/$(cat "$T/pid3"); mkdir -p "$P/task/1" "$P/task/2"; echo game > "$P/comm"; echo '1 (ga) me) Z 1' > "$P/task/1/stat"; echo '2 (ga) me) D 1' > "$P/task/2/stat"; printf os_acquire_rwlock_read > "$P/task/2/wchan"
ARARYA_PROC=$T/proc python3 -I "$S/forceclose.py"; [ $? = 2 ] && grep -q 'driver of the graphics card' "$T/did" && grep -q 'special:stuck' "$T/did" && ok "says when the driver holds it, and moves the window away" || no "held"
echo quickshell > "$P/comm"; win "$(cat "$T/pid3")"; ARARYA_PROC=$T/proc python3 -I "$S/forceclose.py"; grep -q 'desktop itself' "$T/did" && ok "leaves the desktop alone" || no "desktop"
exit $bad
