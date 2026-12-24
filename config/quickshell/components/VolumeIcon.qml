import QtQuick
import QtQuick.Shapes
import qs.config

// Speaker whose waves follow the volume; silent (0% or muted) gets a cross
Item {
    id: root
    property real level: 0           // 0..1
    property bool muted: false
    property int size: 20
    property color color: Theme.variant
    readonly property bool silent: muted || level < 0.005
    implicitWidth: size; implicitHeight: size
    property real shown: silent ? 0 : level
    Behavior on shown { Anim { type: Anim.Effects } }

    Item {
        anchors.centerIn: parent
        width: 24; height: 24
        scale: root.size / 24

        component Stroke: ShapePath {
            fillColor: "transparent"; strokeColor: root.color; strokeWidth: 1.8
            capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
        }
        // n: 0 inner wave, 1 outer wave. Each grows from its middle over its half of the range.
        component Wave: Shape {
            id: wave
            property int n: 0
            readonly property real part: Math.max(0, Math.min(1, root.shown * 2 - n))
            readonly property real r: n === 0 ? 4 : 8
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            opacity: 1 - cross.opacity
            Stroke {
                strokeColor: Qt.alpha(root.color, 0.25)
                PathAngleArc { centerX: 12; centerY: 12; radiusX: wave.r; radiusY: wave.r; startAngle: -48; sweepAngle: 96 }
            }
            Stroke {
                strokeColor: wave.part > 0 ? root.color : "transparent"
                PathAngleArc { centerX: 12; centerY: 12; radiusX: wave.r; radiusY: wave.r; startAngle: -48 * wave.part; sweepAngle: 96 * wave.part }
            }
        }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            Stroke { PathSvg { path: "M 3 9.5 H 6 L 11 5 V 19 L 6 14.5 H 3 Z" } }
        }
        Wave { n: 0 }
        Wave { n: 1 }
        Shape {
            id: cross
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            opacity: root.silent ? 1 : 0
            Behavior on opacity { Anim { type: Anim.Effects } }
            Stroke { PathSvg { path: "M 15.5 9.5 L 20.5 14.5 M 20.5 9.5 L 15.5 14.5" } }
        }
    }
}
