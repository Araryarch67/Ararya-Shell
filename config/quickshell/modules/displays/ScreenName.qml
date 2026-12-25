import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.components
import qs.services

// A big number on every screen, to know which is which
PanelWindow {
    id: root
    required property var modelData
    readonly property var m: Displays.list.find(x => x.name === modelData.name) ?? null
    screen: modelData
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "ararya-shell-name"
    mask: Region {}
    implicitWidth: 300; implicitHeight: 220
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: 240; height: 176; radius: 44; color: Theme.accent
        scale: 0.6; opacity: 0
        Component.onCompleted: { scale = 1; opacity = 1; }
        Behavior on scale { Anim {} }
        Behavior on opacity { Anim { type: Anim.Effects } }
        Column {
            anchors.centerIn: parent
            Label { anchors.horizontalCenter: parent.horizontalCenter; text: root.m ? Displays.number(root.m) : "?"; bold: true; font.pixelSize: 84; color: Theme.accentText }
            Label { width: 210; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: root.m ? Displays.label(root.m) : root.modelData.name; color: Theme.accentText }
        }
    }
}
