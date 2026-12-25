import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services

// Tombol 80x80 seperti caelestia-shell, dengan Rara di tengah. Semua kecuali tidur perlu ditekan dua kali.
FocusScope {
    id: root
    property bool quiet: false       // beside the notifications: nothing is chosen until you point at it
    property int index: quiet ? -1 : 0
    onQuietChanged: index = quiet ? -1 : 0
    property int armed: -1
    implicitWidth: 80
    implicitHeight: col.implicitHeight
    focus: true
    onIndexChanged: armed = -1

    readonly property var items: [
        { glyph: "logout", confirm: true, cmd: ["sh", "-c", "command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"] },
        { glyph: "power_settings_new", confirm: true, cmd: ["systemctl", "poweroff"] },
        { glyph: "bedtime", cmd: ["systemctl", "suspend"] },
        { glyph: "restart_alt", confirm: true, cmd: ["systemctl", "reboot"] }
    ]
    function run(i) {
        const it = items[i];
        if (it.confirm && armed !== i) { armed = i; return; }
        Shell.close();
        Quickshell.execDetached(it.cmd);
    }
    Timer { running: root.armed >= 0; interval: 4000; onTriggered: root.armed = -1 }
    Keys.onPressed: ev => {
        if (ev.key === Qt.Key_Down || ev.key === Qt.Key_Tab) index = Math.min(3, index + 1);
        else if (ev.key === Qt.Key_Up || ev.key === Qt.Key_Backtab) index = Math.max(0, index - 1);
        else if ((ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) && !ev.isAutoRepeat) run(index);
        else return;
        ev.accepted = true;
    }
    Column {
        id: col
        spacing: 16
        PowerKey { index: 0; menu: root }
        PowerKey { index: 1; menu: root }
        // pull her, or anything beside the buttons, to the left for the notifications
        Item {
            width: 80; height: 84
            Rara { anchors.centerIn: parent; size: 62; mood: root.armed >= 0 ? "worry" : root.index === 2 ? "sleep" : "happy" }
        }
        PowerKey { index: 2; menu: root }
        PowerKey { index: 3; menu: root }
    }
}
