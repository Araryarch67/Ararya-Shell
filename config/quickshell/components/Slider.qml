import QtQuick
import qs.config

// Slider datar dengan pegangan tegak
Item {
    id: root
    property real value: 0
    property bool off: false
    signal moved(real v)
    signal scrolled(int step)
    readonly property bool navStop: true
    readonly property int navRadius: 14
    function nudge(n) { scrolled(n); }
    implicitHeight: 28
    readonly property real v: Math.max(0, Math.min(1, value))
    property real shown: v
    Behavior on shown { enabled: !area.pressed; Anim { type: Anim.Effects } }
    readonly property real at: shown * (width - 4)

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, root.at - 5); height: 10; radius: 5
        color: root.off ? Theme.dim : Theme.accent
        Behavior on color { CAnim {} }
    }
    Rectangle {
        anchors { verticalCenter: parent.verticalCenter; right: parent.right }
        width: Math.max(0, root.width - root.at - 9); height: 10; radius: 5
        color: Theme.line
    }
    Rectangle {
        x: root.at
        anchors.verticalCenter: parent.verticalCenter
        width: 4; height: area.pressed ? 26 : 20; radius: 2
        color: root.off ? Theme.dim : Theme.accent
        Behavior on height { Anim { type: Anim.FastSpatial } }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        function set(x) { root.moved(Math.max(0, Math.min(1, x / width))); }
        onPressed: mouse => set(mouse.x)
        onPositionChanged: mouse => { if (pressed) set(mouse.x); }
        onWheel: wheel => root.scrolled(wheel.angleDelta.y > 0 ? 1 : -1)
    }
}
