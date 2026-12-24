import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services

// Tombol 80x80 seperti caelestia-shell. Semua kecuali tidur perlu ditekan dua kali.
FocusScope {
    id: root
    property int index: 0
    property int armed: -1
    implicitWidth: 80
    implicitHeight: 4 * 80 + 3 * 16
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
        spacing: 16
        Repeater {
            model: root.items
            Rectangle {
                id: btn
                required property var modelData
                required property int index
                readonly property bool sel: root.index === index
                readonly property bool sure: root.armed === index
                width: 80; height: 80
                radius: area.pressed ? 12 : (sel ? 28 : 20)
                color: sure ? Theme.critical : (sel ? Theme.selected : Theme.card)
                Enter { of: btn; order: btn.index; dx: 60; dy: 0; zoom: 0.7 }
                scale: area.pressed ? 0.94 : 1
                Behavior on scale { Anim { type: Anim.FastSpatial } }
                Behavior on radius { Anim { type: Anim.FastSpatial } }
                Behavior on color { CAnim {} }
                Icon {
                    anchors.centerIn: parent
                    text: btn.sure ? "check" : btn.modelData.glyph
                    size: 34
                    color: btn.sure ? Theme.base : (btn.sel ? Theme.selectedText : Theme.text)
                }
                StateLayer {
                    id: area
                    onPositionChanged: root.index = btn.index
                    onClicked: { root.index = btn.index; root.run(btn.index); }
                }
            }
        }
    }
}
