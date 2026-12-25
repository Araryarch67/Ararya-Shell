import QtQuick
import qs.config
import qs.components
import qs.services

// One display mode with a small drawing of both screens
Rectangle {
    id: root
    required property var modelData
    required property int index
    property bool focused: false
    readonly property string mode: modelData.id
    readonly property bool on: Displays.mode === mode
    signal chosen()
    implicitWidth: 148; implicitHeight: 128
    radius: 20
    enabled: Displays.second || mode === "internal"
    opacity: enabled ? 1 : 0.4
    color: on ? Theme.selected : Theme.card
    border { width: focused ? 2 : 0; color: Theme.accent }
    Behavior on color { CAnim {} }

    component Screen: Rectangle {
        property bool lit
        property string num
        radius: 5
        color: lit ? Theme.accent : "transparent"
        border { width: lit ? 0 : 1.5; color: Theme.dim }
        Behavior on color { CAnim {} }
        Label { anchors.centerIn: parent; text: parent.num; visible: parent.lit; bold: true; color: Theme.accentText; font.pixelSize: Theme.px(12) }
    }
    Item {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 24; width: 92; height: 40
        // laptop
        Screen { id: lap; x: 0; y: 11; width: 36; height: 24; lit: root.mode !== "external"; num: "1" }
        Rectangle { x: Displays.laptop ? -4 : 9; y: 37; width: Displays.laptop ? 44 : 18; height: 3; radius: 1.5; color: lap.lit ? Theme.accent : Theme.dim }
        // second screen
        Screen { id: mon; x: 44; y: 0; width: 48; height: 31; lit: root.mode !== "internal"; num: root.mode === "extend" ? "2" : "1" }
        Rectangle { x: 66; y: 31; width: 4; height: 6; color: mon.lit ? Theme.accent : Theme.dim }
        Rectangle { x: 58; y: 37; width: 20; height: 3; radius: 1.5; color: mon.lit ? Theme.accent : Theme.dim }
    }
    Label {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 8; bottomMargin: 18 }
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: root.modelData.name; bold: root.on
        font.pixelSize: Theme.px(12)
        color: root.on ? Theme.selectedText : Theme.text
    }
    StateLayer { onClicked: root.chosen() }
}
