import QtQuick
import qs.config
import qs.components
import qs.modules.settings

// How far a download is, with a button to stop it
Row {
    id: root
    property var of              // the process that fetches: running, step, part, then
    property bool mine: true     // it fetches the thing this stands beside
    visible: of.running && mine; anchors.verticalCenter: parent?.verticalCenter; spacing: 12
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter; width: 150; height: 8; radius: 4; color: Theme.line
        Rectangle { height: 8; radius: 4; color: Theme.accent; width: Math.max(8, parent.width * (root.of.step === "open" ? 1 : root.of.part)); Behavior on width { Anim { type: Anim.Effects } } }
    }
    Btn { icon: "close"; word: "Stop"; onClicked: { root.of.then = null; root.of.running = false; } }
}
