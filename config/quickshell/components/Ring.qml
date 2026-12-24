import QtQuick
import QtQuick.Shapes
import qs.config

// Progres melingkar dengan celah; bagian terisi bisa bergelombang
Shape {
    id: root
    property real value: 0
    property real stroke: 6
    property real start: -90
    property real sweep: 360
    property color tone: Theme.accent
    property color track: Theme.line
    property bool wavy: false
    property bool moving: false
    property real phase: 0
    property real grown: 0            // fills up when it appears
    NumberAnimation on grown { from: 0; to: 1; duration: 1100 * Config.speed; easing.type: Easing.OutQuint }
    readonly property real v: Math.max(0, Math.min(1, value * grown))
    readonly property real r: (Math.min(width, height) - stroke) / 2 - (wavy ? 2 : 0)
    readonly property real gap: r > 0 ? (stroke + 4) / r * 180 / Math.PI : 0
    preferredRendererType: Shape.CurveRenderer
    NumberAnimation on phase { running: root.moving && !Config.calm; from: 0; to: Math.PI * 2; duration: 2000; loops: Animation.Infinite }

    ShapePath {
        strokeColor: root.track; strokeWidth: root.stroke; fillColor: "transparent"; capStyle: ShapePath.RoundCap
        PathAngleArc {
            centerX: root.width / 2; centerY: root.height / 2; radiusX: root.r; radiusY: root.r
            startAngle: root.start + root.sweep * root.v + root.gap
            sweepAngle: Math.max(0.01, root.sweep * (1 - root.v) - root.gap * (root.sweep >= 360 ? 2 : 1))
        }
    }
    ShapePath {
        strokeColor: root.tone; strokeWidth: root.stroke; fillColor: "transparent"
        capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
        PathPolyline {
            path: {
                const n = Math.max(2, Math.ceil(root.sweep * root.v / 2)), pts = [];
                for (let i = 0; i <= n; i++) {
                    const a = (root.start + root.sweep * root.v * i / n) * Math.PI / 180;
                    const r = root.r + (root.wavy ? 2 * Math.sin(a * 16 + root.phase) : 0);
                    pts.push(Qt.point(root.width / 2 + r * Math.cos(a), root.height / 2 + r * Math.sin(a)));
                }
                return pts;
            }
        }
    }
}
