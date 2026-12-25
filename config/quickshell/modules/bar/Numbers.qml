import QtQuick
import Quickshell.Hyprland
import qs.config
import qs.components

// Gaya angka; penandanya meregang seperti ActiveIndicator caelestia-shell (GPL-3.0)
Rectangle {
    id: root
    readonly property int count: Config.s.workspaces
    readonly property int activeId: Math.max(1, Hyprland.focusedWorkspace?.id ?? 1)
    readonly property int page: Math.floor((activeId - 1) / count) * count
    readonly property int at: activeId - 1 - page
    implicitWidth: Theme.barInner
    implicitHeight: count * 32 + 8
    radius: width / 2
    color: Theme.card
    property real from: 0
    property real to: 32
    function move() {
        const up = at * 32 < from;
        a.stop(); b.stop();
        a.to = at * 32; b.to = at * 32 + 32;
        a.duration = (up ? 500 : 750) * Config.speed; b.duration = (up ? 750 : 500) * Config.speed;
        a.start(); b.start();
    }
    onAtChanged: move()
    Component.onCompleted: { from = at * 32; to = from + 32; }
    Anim { id: a; target: root; property: "from" }
    Anim { id: b; target: root; property: "to" }
    Rectangle { x: 4; y: 4 + root.from; width: 32; height: Math.max(20, root.to - root.from); radius: 16; color: Theme.accent }
    Repeater {
        model: root.count
        Label {
            id: num
            required property int index
            readonly property int wsId: root.page + index + 1
            readonly property bool active: root.activeId === wsId
            readonly property bool used: (Hyprland.workspaces.values.find(w => w.id === wsId)?.toplevels.values.length ?? 0) > 0
            x: 4; y: 4 + index * 32; width: 32; height: 32; rotation: Theme.upright
            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
            text: wsId
            bold: active
            color: active ? Theme.accentText : (used ? Theme.text : Theme.dim)
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Hyprland.dispatch(`hl.dsp.focus({ workspace = ${num.wsId} })`) }
        }
    }
}
