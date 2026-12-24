import QtQuick
import qs.config
import qs.components

// Slider tegak 30x150; pegangannya menampilkan angka selagi bergerak
Rectangle {
    id: root
    property string icon
    property real value
    property bool moving: false
    signal moved(real v)
    signal scrolled(int step)
    width: 30; height: 150; radius: 15
    color: Theme.surface
    property real shown: value
    Behavior on shown { NumberAnimation { duration: 400; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
    onValueChanged: { moving = true; rest.restart(); }
    Timer { id: rest; interval: 700; onTriggered: root.moving = area.pressed }

    Rectangle {
        y: knob.y
        width: parent.width; height: parent.height - y; radius: 15
        color: Theme.accent
    }
    Rectangle {
        id: knob
        y: (1 - Math.max(0, Math.min(1, root.shown))) * (root.height - height)
        width: 30; height: 30; radius: 15
        color: Theme.text
        Icon { anchors.centerIn: parent; text: root.icon; size: 17; color: Theme.base; scale: root.moving ? 0.3 : 1; opacity: root.moving ? 0 : 1
            Behavior on scale { Anim { type: Anim.Effects } }
            Behavior on opacity { Anim { type: Anim.Effects } } }
        Label { anchors.centerIn: parent; text: Math.round(root.value * 100); color: Theme.base; bold: true; font { pixelSize: Theme.px(12) } scale: root.moving ? 1 : 0.3; opacity: root.moving ? 1 : 0
            Behavior on scale { Anim { type: Anim.Effects } }
            Behavior on opacity { Anim { type: Anim.Effects } } }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        function set(y) { root.moved(Math.max(0, Math.min(1, 1 - (y - 15) / (height - 30)))); }
        onPressed: mouse => set(mouse.y)
        onPositionChanged: mouse => { if (pressed) set(mouse.y); }
        onReleased: rest.restart()
        onWheel: wheel => root.scrolled(wheel.angleDelta.y > 0 ? 1 : -1)
    }
}
