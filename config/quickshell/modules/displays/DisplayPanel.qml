import QtQuick
import qs.config
import qs.components
import qs.services

// SUPER + P: pick how the screens are used
FocusScope {
    id: root
    implicitWidth: 4 * 148 + 3 * 12
    implicitHeight: col.implicitHeight
    focus: true
    property int index: Math.max(0, Displays.modes.findIndex(m => m.id === Displays.mode))
    function step(d) {
        const n = Displays.second ? 4 : 1;
        index = (index + d + n) % n;
    }
    function choose(id) { Shell.close(); if (id !== Displays.mode) Displays.setMode(id); }
    Keys.onPressed: ev => {
        if (ev.key === Qt.Key_Left || ev.key === Qt.Key_Backtab) step(-1);
        else if (ev.key === Qt.Key_Right || ev.key === Qt.Key_Tab) step(1);
        else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) choose(Displays.modes[index].id);
        else if (ev.key >= Qt.Key_1 && ev.key <= Qt.Key_4 && (Displays.second || ev.key === Qt.Key_1)) choose(Displays.modes[ev.key - Qt.Key_1].id);
        else return;
        ev.accepted = true;
    }
    Column {
        id: col
        width: parent.width
        spacing: 14
        Item {
            width: parent.width; height: 36
            Column {
                anchors.verticalCenter: parent.verticalCenter
                Label { text: "Displays"; bold: true; font.pixelSize: Theme.px(17) }
                Label {
                    color: Theme.dim; font.pixelSize: Theme.px(12)
                    text: Displays.second ? Displays.others.map(m => Displays.label(m)).join(", ") + " connected" : "No second screen. Plug one in and it shows up here."
                }
            }
            IconButton {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                icon: "tune"
                onClicked: { Shell.close(); Shell.settingsPage = 3; Shell.settings = true; }
            }
        }
        Row {
            spacing: 12
            Repeater {
                model: Displays.modes
                ModeCard { focused: root.index === index; onChosen: root.choose(modelData.id) }
            }
        }
    }
}
