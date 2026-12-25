pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// When nobody uses the computer: lock, screen off, sleep. hypridle.conf reads the file written here.
Singleton {
    id: root
    readonly property string text: {
        const s = Config.s, out = ["# Written by Ararya Shell Settings > Power"];
        const add = (min, run, back) => { if (min > 0) out.push("listener {", "    timeout = " + Math.round(min * 60), "    on-timeout = " + run, ...(back ? ["    on-resume = " + back] : []), "}"); };
        add(s.idleLock, "loginctl lock-session");
        add(s.idleScreen, "hyprctl dispatch 'hl.dsp.dpms({ action = \"off\" })'", "hyprctl dispatch 'hl.dsp.dpms({ action = \"on\" })'");
        if (s.idleSleep === s.idleSleepAc) add(s.idleSleep, "systemctl suspend");
        else {
            add(s.idleSleep, "grep -qs 1 /sys/class/power_supply/A*/online || systemctl suspend");
            add(s.idleSleepAc, "grep -qs 1 /sys/class/power_supply/A*/online && systemctl suspend");
        }
        return out.join("\n") + "\n";
    }
    property bool ready: false
    Component.onCompleted: { ready = true; save.restart(); }
    onTextChanged: if (ready) save.restart()
    Timer {
        id: save
        interval: 900
        onTriggered: Quickshell.execDetached(["sh", "-c", 'f="${ARARYA_HYPR:-$HOME/.config/hypr}/idle-data.conf"; [ "$(cat "$f" 2>/dev/null; echo .)" = "$1$(echo; echo .)" ] && exit; [ "$(cat "$f" 2>/dev/null)" = "$(printf %s "$1")" ] && exit; printf %s "$1" > "$f"; p=""; for x in $(pgrep -u "$(id -u)" -x hypridle); do tr "\\0" "\\n" 2>/dev/null < /proc/$x/environ | grep -qxF "WAYLAND_DISPLAY=$WAYLAND_DISPLAY" && p="$p $x"; done; [ -n "$p" ] || exit 0; kill $p; sleep .3; exec setsid -f hypridle >/dev/null 2>&1', "sh", root.text])
    }
}
