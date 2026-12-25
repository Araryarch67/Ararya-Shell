import QtQuick

// A strip at the edge of the screen: hover, scroll, or drag into the screen
Item {
    id: edge
    property bool upright: false             // left or right, so it is dragged sideways
    property bool turned: false              // dragged down or right
    property alias hovered: over.hovered
    property alias grabbed: grab.pressed
    signal dragged()
    signal held()                            // the same drag goes on, or you keep holding it there
    signal scrolled(int step)
    HoverHandler { id: over }
    MouseArea {
        id: grab
        anchors.fill: parent
        property point from
        property bool done: false
        property real d: 0
        onPressed: m => { from = Qt.point(m.x, m.y); done = false; d = 0; }
        Timer { id: hold; interval: 600; onTriggered: if (grab.d > 40) edge.held() }
        onReleased: hold.stop()
        onCanceled: hold.stop()
        onPositionChanged: m => { d = (edge.upright ? from.x - m.x : from.y - m.y) * (edge.turned ? -1 : 1); if (!done && d > 40) { done = true; edge.dragged(); hold.start(); } else if (hold.running && d > 240) { hold.stop(); edge.held(); } }
        property real sum: 0
        onWheel: w => { sum += w.angleDelta.y || w.angleDelta.x; if (Math.abs(sum) < 120) return; edge.scrolled(sum > 0 ? 1 : -1); sum = 0; }
    }
}
