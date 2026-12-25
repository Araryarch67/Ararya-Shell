import QtQuick
import QtQuick.Shapes
import qs.config

// The progress of what plays, as Material 3 Expressive draws it: a wave up to the handle, a line after it.
// The wave runs while it plays, and lies down when it pauses or while you drag.
Item {
    id: root
    property real value: 0              // 0 to 1
    property bool moving: false
    property color tone: Theme.accent
    property color track: Theme.line
    property int stroke: 5
    property real length: 34            // of one wave
    readonly property bool dragging: area.pressed
    readonly property real held: area.at // where it would jump to
    signal moved(real v)
    signal nudged(int n)
    readonly property bool navStop: enabled
    readonly property int navRadius: 14
    function nudge(n) { nudged(n); }
    implicitHeight: 28

    property real shown: dragging ? held : Math.max(0, Math.min(1, value))
    Behavior on shown { enabled: !root.dragging; NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
    readonly property real at: stroke / 2 + shown * (width - stroke)
    property real high: moving && !dragging ? 4 : 0
    Behavior on high { Anim { type: Anim.FastSpatial } }
    property real phase: 0
    NumberAnimation on phase { running: root.moving && root.visible && !Config.calm; from: 0; to: Math.PI * 2; duration: 1500; loops: Animation.Infinite }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: root.tone; strokeWidth: root.stroke; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
            PathPolyline {
                path: {
                    const from = root.stroke / 2, to = Math.max(from + 0.01, root.at - 8), mid = root.height / 2, n = Math.max(1, Math.ceil((to - from) / 2)), out = [];
                    for (let i = 0; i <= n; i++) {
                        const x = from + (to - from) * i / n;
                        out.push(Qt.point(x, mid + root.high * Math.min(1, (x - from) / 12, (to - x) / 12 + 0.25) * Math.sin(x / root.length * Math.PI * 2 - root.phase)));
                    }
                    return out;
                }
            }
        }
    }
    Rectangle { anchors.verticalCenter: parent.verticalCenter; x: Math.min(parent.width - width, root.at + 7); width: Math.max(0, parent.width - root.at - 7); height: root.stroke; radius: height / 2; color: root.track }
    Rectangle { visible: root.width - root.at > 16; anchors { right: parent.right; rightMargin: 1; verticalCenter: parent.verticalCenter } width: 3; height: 3; radius: 2; color: root.tone }
    Rectangle {
        x: root.at - width / 2; anchors.verticalCenter: parent.verticalCenter
        width: root.dragging ? 3 : 4; height: root.dragging ? 26 : 20; radius: 2; color: root.tone
        Behavior on height { Anim { type: Anim.FastSpatial } }
    }
    MouseArea {
        id: area
        property real at: 0
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        function put(x) { at = Math.max(0, Math.min(1, x / width)); }
        onPressed: mouse => put(mouse.x)
        onPositionChanged: mouse => { if (pressed) put(mouse.x); }
        onReleased: root.moved(at)
        onWheel: wheel => root.nudged(wheel.angleDelta.y > 0 ? 1 : -1)
    }
}
