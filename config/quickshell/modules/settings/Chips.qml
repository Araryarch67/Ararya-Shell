import QtQuick
import qs.config
import qs.components

// Choices as chips; options: [{ name, value, brand }], brand is a logo of Brand.qml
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
            readonly property bool logo: !!chip.modelData.brand && pic.logo !== null
            width: word.implicitWidth + 24 + (logo ? 20 : 0); height: 30; radius: 15
            color: on ? Theme.accent : Theme.surface
            Behavior on color { CAnim {} }
            Brand { id: pic; x: 11; anchors.verticalCenter: parent.verticalCenter; visible: chip.logo; of: chip.modelData.brand ?? ""; size: 15; plain: chip.on; tone: chip.on ? Theme.accentText : Theme.variant }
            Label { id: word; anchors { centerIn: parent; horizontalCenterOffset: chip.logo ? 10 : 0 } text: chip.modelData.name; bold: chip.on; color: chip.on ? Theme.accentText : Theme.variant; font.pixelSize: Theme.px(12) }
            StateLayer { onClicked: root.picked(chip.modelData.value) }
        }
    }
}
