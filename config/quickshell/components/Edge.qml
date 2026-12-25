import QtQuick

// A strip at the edge of the screen: hover, scroll, or drag into the screen
Item {
    id: edge
    property bool upright: false             // left or right, so it is dragged sideways
    property bool turned: false              // dragged down or right
    property alias hovered: over.hovered
    signal dragged()
    signal scrolled(int step)
    HoverHandler { id: over }
    MouseArea {
        anchors.fill: parent
        property point from
        property bool done: false
        onPressed: m => { from = Qt.point(m.x, m.y); done = false; }
        onPositionChanged: m => { const d = (edge.upright ? from.x - m.x : from.y - m.y) * (edge.turned ? -1 : 1); if (!done && d > 40) { done = true; edge.dragged(); } }
        property real sum: 0
        onWheel: w => { sum += w.angleDelta.y || w.angleDelta.x; if (Math.abs(sum) < 120) return; edge.scrolled(sum > 0 ? 1 : -1); sum = 0; }
    }
}
