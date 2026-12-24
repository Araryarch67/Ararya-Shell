import QtQuick
import qs.config
import qs.components

// Choices as chips; options: [{ name, value }]
Flow {
    id: root
    property var options: []
    property var value
    signal picked(var v)
    spacing: 8
    Repeater {
        model: root.options
        Rectangle {
            id: chip
            required property var modelData
            readonly property bool on: root.value === modelData.value
            width: word.implicitWidth + 24; height: 30; radius: 15
            color: on ? Theme.accent : Theme.surface
            Behavior on color { CAnim {} }
            Label { id: word; anchors.centerIn: parent; text: chip.modelData.name; bold: chip.on; color: chip.on ? Theme.accentText : Theme.variant; font.pixelSize: Theme.px(12) }
            StateLayer { onClicked: root.picked(chip.modelData.value) }
        }
    }
}
