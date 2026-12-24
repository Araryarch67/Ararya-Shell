import QtQuick
import QtQuick.Shapes
import qs.config

// Arch logo drawn as a shape: the font glyph carries a small TM mark that pushes it off centre
Item {
    id: root
    property int size: 21
    property color color: Theme.accent
    implicitWidth: size; implicitHeight: size
    Shape {
        // the shape spans 22.78 x 22.79 units
        width: 22.78; height: 22.79
        anchors.centerIn: parent
        scale: root.size / 22.79
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            fillColor: root.color
            PathSvg { path: "M11.39 0C10.376 2.487 9.764 4.115 8.635 6.527c.693.734 1.543 1.589 2.923 2.554-1.484-.61-2.496-1.224-3.252-1.86C6.86 10.237 4.596 14.533 0 22.79c3.612-2.085 6.412-3.37 9.021-3.862a6.61 6.61 0 0 1-.171-1.547l.003-.115c.058-2.315 1.261-4.095 2.687-3.973 1.426.12 2.534 2.096 2.478 4.409a6.52 6.52 0 0 1-.146 1.243c2.58.505 5.352 1.787 8.914 3.844-.702-1.293-1.33-2.459-1.929-3.57-.943-.73-1.926-1.682-3.933-2.713 1.38.359 2.367.772 3.137 1.234C13.971 6.406 13.479 4.9 11.391 0z" }
        }
    }
}
