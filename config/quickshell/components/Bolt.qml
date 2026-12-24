import QtQuick
import QtQuick.Shapes

// Petir yang digambar sendiri; tajam di semua ukuran
Shape {
    id: root
    property color color
    width: height * 0.62
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        fillColor: root.color
        strokeColor: root.color
        strokeWidth: root.height * 0.08
        joinStyle: ShapePath.RoundJoin
        scale: Qt.size(root.width, root.height)
        PathPolyline { path: [Qt.point(0.62, 0.05), Qt.point(0.08, 0.57), Qt.point(0.46, 0.57), Qt.point(0.38, 0.95), Qt.point(0.92, 0.41), Qt.point(0.54, 0.41), Qt.point(0.62, 0.05)] }
    }
}
