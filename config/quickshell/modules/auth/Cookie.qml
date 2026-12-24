import QtQuick
import QtQuick.Shapes

// Material 3 expressive shape: a flower with round petals and small dips between them.
// The number of petals, how deep the dips are (0 is a circle) and the turn can be animated.
Shape {
    id: root
    property color color
    property real bumps: 6
    property real depth: 0.2
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        strokeWidth: -1
        fillColor: root.color
        PathPolyline {
            path: {
                const out = [], r = Math.min(root.width, root.height) / 2, n = 240, soft = 0.35;
                for (let i = 0; i <= n; i++) {
                    const a = i / n * 2 * Math.PI, w = Math.sin(root.bumps * a / 2);
                    // |cos| gives round petals; the softened root keeps the dips from being sharp
                    const c = (Math.sqrt(1 - w * w + soft * soft) - soft) / (Math.sqrt(1 + soft * soft) - soft);
                    const d = r * (1 - root.depth * (1 - c));
                    out.push(Qt.point(root.width / 2 + d * Math.cos(a), root.height / 2 + d * Math.sin(a)));
                }
                return out;
            }
        }
    }
}
