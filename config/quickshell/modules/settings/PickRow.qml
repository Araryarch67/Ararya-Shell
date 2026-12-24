import QtQuick
import qs.config
import qs.components

// Setting with several choices shown as chips; options: [{ name, value }]
Column {
    id: root
    property string title
    property var options: []
    property var value
    signal picked(var v)
    width: parent?.width ?? 0
    leftPadding: 18; rightPadding: 18; topPadding: 10; bottomPadding: 10
    spacing: 10
    Label { text: root.title; font.pixelSize: Theme.px(14) }
    Flow {
        width: root.width - 36
        spacing: 8
        Repeater {
            model: root.options
            Rectangle {
                id: chip
                required property var modelData
                readonly property bool on: root.value === modelData.value
                width: word.implicitWidth + 26; height: 32; radius: 16
                color: on ? Theme.accent : Theme.surface
                Behavior on color { CAnim {} }
                Label { id: word; anchors.centerIn: parent; text: chip.modelData.name; bold: chip.on; color: chip.on ? Theme.accentText : Theme.variant }
                StateLayer { onClicked: if (!chip.on) root.picked(chip.modelData.value) }
            }
        }
    }
}
