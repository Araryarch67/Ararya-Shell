import QtQuick
import QtQuick.Effects
import Quickshell.Services.SystemTray
import qs.config
import qs.components

// Aplikasi latar dalam wadah sendiri, sejajar dengan ikon status
Rectangle {
    id: root
    property var window
    visible: Config.s.showTray && SystemTray.items.values.length > 0
    implicitWidth: Theme.barInner
    implicitHeight: list.implicitHeight + 12
    radius: width / 2
    color: Theme.card
    Behavior on implicitHeight { Anim {} }
    Column {
        id: list
        anchors { top: parent.top; topMargin: 6; horizontalCenter: parent.horizontalCenter }
        Repeater {
            model: SystemTray.items
            Item {
                id: tray
                required property var modelData
                width: 32; height: 30
                Image {
                    anchors.centerIn: parent
                    width: 16; height: 16
                    sourceSize { width: 32; height: 32 }
                    source: tray.modelData.icon
                    opacity: area.containsMouse ? 1 : 0.8
                    scale: area.containsMouse ? 1.15 : 1
                    Behavior on scale { Anim { type: Anim.FastSpatial } }
                    layer.enabled: !area.containsMouse
                    layer.textureSize: Qt.size(32, 32)
                    layer.effect: MultiEffect { saturation: -1 }
                }
                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (tray.modelData.hasMenu && (mouse.button === Qt.RightButton || tray.modelData.onlyMenu)) {
                            const p = tray.mapToItem(null, tray.width + 16, 0);
                            tray.modelData.display(root.window, p.x, p.y);
                        } else {
                            tray.modelData.activate();
                        }
                    }
                }
            }
        }
    }
}
