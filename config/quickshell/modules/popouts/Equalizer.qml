import QtQuick
import qs.config
import qs.components
import qs.services

Column {
    id: root
    width: parent?.width ?? 0
    spacing: 10
    Item {
        width: root.width; height: 32
        Label { anchors.verticalCenter: parent.verticalCenter; text: "Equalizer"; color: Theme.dim; font.pixelSize: Theme.px(12) }
        Toggle { anchors { right: parent.right; verticalCenter: parent.verticalCenter } on: Eq.on; onToggled: Config.s.eqOn = !Eq.on }
    }
    Row {
        visible: Eq.on
        spacing: 6
        Repeater {
            model: Eq.presets
            Rectangle {
                id: chip
                required property var modelData
                readonly property bool on: Eq.preset === modelData.name
                width: word.implicitWidth + 24; height: 30; radius: 15
                color: on ? Theme.accent : Theme.card
                Behavior on color { CAnim {} }
                Label { id: word; anchors.centerIn: parent; text: chip.modelData.name; bold: chip.on; color: chip.on ? Theme.accentText : Theme.variant; font.pixelSize: Theme.px(12) }
                StateLayer { onClicked: Eq.use(chip.modelData) }
            }
        }
    }
    Row {
        visible: Eq.on
        Repeater { model: 10; EqBand {} }
    }
}
