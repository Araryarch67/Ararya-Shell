import QtQuick
import QtQuick.Shapes
import qs.config

// Sudut cekung. rotation: 0 kiri atas, 90 kanan atas, 180 kanan bawah, 270 kiri bawah
Shape {
    id: root
    property real size: Theme.radius
    width: size
    height: size
    visible: size > 0.5
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        strokeWidth: -1
        fillColor: Theme.base
        startX: 0; startY: 0
        PathLine { x: root.size; y: 0 }
        PathArc { x: 0; y: root.size; radiusX: root.size; radiusY: root.size; direction: PathArc.Counterclockwise }
        PathLine { x: 0; y: 0 }
    }
}
