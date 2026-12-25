import QtQuick
import QtQuick.Shapes
import qs.config
import qs.components

// Hantu kecil; matanya melirik ke arah Pac-Man
Item {
    id: root
    property color body: Theme.variant
    property int look: 0
    Behavior on body { CAnim {} }
    Shape {
        width: 18; height: 18
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            fillColor: root.body
            PathSvg { path: "M1 17.5 V9 A8 8 0 0 1 17 9 V17.5 L14.3 15 L11.7 17.5 L9 15 L6.3 17.5 L3.7 15 Z" }
        }
    }
    Repeater {
        model: [4, 10]
        Rectangle {
            required property int modelData
            x: modelData; y: 6
            width: 4; height: 5; radius: 2
            color: Theme.card
            Rectangle {
                x: 1 + (Theme.flat ? root.look : 0); y: 1.5 + (Theme.flat ? 0 : root.look * 1.5)
                width: 2; height: 2; radius: 1
                color: root.body
                Behavior on y { Anim { type: Anim.Effects } }
                Behavior on x { Anim { type: Anim.Effects } }
            }
        }
    }
}
