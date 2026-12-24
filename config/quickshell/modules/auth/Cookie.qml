import QtQuick
import QtQuick.Shapes

// Material 3 expressive shape: a circle with soft bumps. Bumps and turn can be animated.
Shape {
    id: root
    property color color
    property real bumps: 9
    property real depth: 0.07
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        strokeWidth: -1
        fillColor: root.color
        PathPolyline {
            path: {
                const out = [], r = Math.min(root.width, root.height) / 2, n = 144;
                for (let i = 0; i <= n; i++) {
                    const a = i / n * 2 * Math.PI, d = r * (1 - root.depth + root.depth * Math.cos(root.bumps * a));
                    out.push(Qt.point(root.width / 2 + d * Math.cos(a), root.height / 2 + d * Math.sin(a)));
                }
                return out;
            }
        }
    }
}
