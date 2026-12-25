import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.components
import qs.services

// "Keep this?" after a change of the screens. It sits on every screen, in case one of them went dark.
PanelWindow {
    id: root
    required property var modelData
    screen: modelData
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "ararya-shell-confirm"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    anchors.top: true
    implicitWidth: Math.min(500, modelData.width); implicitHeight: 110
    mask: Region { item: card }
    component Say: Rectangle {
        id: say
        property string word
        property bool main: false
        signal clicked()
        width: w.implicitWidth + 32; height: 38; radius: 19
        color: main ? Theme.accent : Theme.card
        Label { id: w; anchors.centerIn: parent; text: say.word; bold: say.main; color: say.main ? Theme.accentText : Theme.text }
        StateLayer { tint: say.main ? Theme.accentText : Theme.text; onClicked: say.clicked() }
    }
    Rectangle {
        id: card
        width: parent.width - 24; height: 66; radius: 33
        x: 12; y: -80
        color: Theme.base; border { width: 1; color: Theme.selected }
        Component.onCompleted: y = 24
        Behavior on y { Anim {} }
        focus: true
        Keys.onEscapePressed: Displays.undo()
        Keys.onReturnPressed: Displays.keep()
        Item {
            x: 14; width: 40; height: 40; anchors.verticalCenter: parent.verticalCenter
            Ring { anchors.fill: parent; value: Displays.left / 15; stroke: 4 }
            Label { anchors.centerIn: parent; text: Displays.left; bold: true; font.pixelSize: Theme.px(13) }
        }
        Column {
            x: 68; anchors.verticalCenter: parent.verticalCenter
            Label { text: "Keep this?"; bold: true }
            Label { text: "It goes back by itself"; color: Theme.dim; font.pixelSize: Theme.px(12) }
        }
        Row {
            anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } spacing: 8
            Say { word: "Undo"; onClicked: Displays.undo() }
            Say { word: "Keep"; main: true; onClicked: Displays.keep() }
        }
    }
}
