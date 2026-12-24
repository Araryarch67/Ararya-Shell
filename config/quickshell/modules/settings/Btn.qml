import QtQuick
import qs.config
import qs.components

Rectangle {
    id: root
    property string word
    property string icon
    property bool main: false
    property bool danger: false
    signal clicked()
    implicitWidth: line.implicitWidth + 30; implicitHeight: 34; radius: 17
    color: danger ? Theme.critical : main ? Theme.accent : Theme.surface
    readonly property color fg: danger ? Theme.base : main ? Theme.accentText : Theme.text
    Behavior on color { CAnim {} }
    Row {
        id: line
        anchors.centerIn: parent
        spacing: 6
        Icon { visible: root.icon !== ""; anchors.verticalCenter: parent.verticalCenter; text: root.icon; size: 17; color: root.fg }
        Label { anchors.verticalCenter: parent.verticalCenter; text: root.word; bold: root.main; color: root.fg }
    }
    StateLayer { tint: root.fg; onClicked: root.clicked() }
}
