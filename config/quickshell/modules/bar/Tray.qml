import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Services.SystemTray
import qs.config
import qs.components
import qs.services

// Aplikasi latar dalam wadah sendiri. Paling banyak tiga; sisanya di panel More (popouts/Tray.qml)
Rectangle {
    id: root
    property var window
    visible: Config.s.showTray && SystemTray.items.values.length > 0
    readonly property int most: 3
    // what asks for attention comes first, then the pinned ones
    readonly property var sorted: {
        const rank = t => t.status === Status.NeedsAttention ? 0 : Config.s.trayPins.includes(t.id) ? 1 : 2;
        return [...SystemTray.items.values].map((t, i) => ({ t, i })).sort((a, b) => rank(a.t) - rank(b.t) || a.i - b.i).map(x => x.t);
    }
    readonly property int hidden: Math.max(0, sorted.length - most)
    implicitWidth: Theme.flat ? list.implicitWidth + 12 : Theme.barInner
    implicitHeight: Theme.flat ? Theme.barInner : list.implicitHeight + 12
    radius: Theme.barInner / 2
    Behavior on implicitWidth { Anim {} }
    color: Theme.card
    Behavior on implicitHeight { Anim {} }
    Strip {
        id: list
        anchors.centerIn: parent
        Repeater {
            model: ScriptModel { values: root.sorted.slice(0, root.most) }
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
                            const p = tray.mapToItem(null, ({ left: tray.width + 16, right: -16 })[Theme.bar] ?? 0, ({ top: tray.height + 16, bottom: -16 })[Theme.bar] ?? 0);
                            tray.modelData.display(root.window, p.x, p.y);
                        } else {
                            tray.modelData.activate();
                        }
                    }
                }
            }
        }
        Item {
            id: more
            visible: root.hidden > 0
            width: 32; height: 32
            readonly property bool on: Shell.open === "tray"
            Rectangle {
                anchors.centerIn: parent; width: 28; height: 28; radius: more.on ? 14 : 10; color: more.on ? Theme.accent : Theme.surface
                Behavior on radius { Anim { type: Anim.FastSpatial } }
                Behavior on color { CAnim {} }
                Label { anchors.centerIn: parent; text: "+" + root.hidden; bold: true; color: more.on ? Theme.accentText : Theme.variant; font.pixelSize: Theme.px(11) }
                StateLayer { radius: parent.radius; tint: more.on ? Theme.accentText : Theme.text; onClicked: { const p = more.mapToItem(null, more.width / 2, more.height / 2); Shell.popout("tray", Theme.flat ? p.x : p.y); } }
            }
        }
    }
}
