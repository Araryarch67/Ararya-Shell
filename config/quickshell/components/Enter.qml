import QtQuick
import qs.config

// Brings an item in: it rises, grows and fades in. Give neighbours a rising order to let them follow each other.
//   Enter { of: card; order: 1 }
// Uses transforms, so layouts are never disturbed.
SequentialAnimation {
    id: root
    property Item of
    property int order: 0
    property real dx: 0
    property real dy: 28
    property real zoom: 0.92
    property real tilt: 0             // degrees it leans back before it stands up
    property bool fade: true          // off when the item sets its own opacity
    property bool when: true          // plays each time this becomes true
    property real p: 1
    property bool made: false
    readonly property Translate move: Translate { x: root.dx * (1 - root.p); y: root.dy * (1 - root.p) }
    readonly property Scale grow: Scale {
        origin.x: (root.of?.width ?? 0) / 2; origin.y: (root.of?.height ?? 0) / 2
        xScale: root.zoom + (1 - root.zoom) * root.p; yScale: xScale
    }
    readonly property Rotation lean: Rotation {
        origin.x: (root.of?.width ?? 0) / 2; origin.y: root.of?.height ?? 0
        axis { x: 1; y: 0; z: 0 }
        angle: root.tilt * (1 - root.p)
    }
    function go() {
        if (!of) return;
        stop();
        p = 0;
        if (fade) of.opacity = 0;
        start();
    }
    Component.onCompleted: { if (of) of.transform = tilt === 0 ? [grow, move] : [lean, grow, move]; made = true; if (when) go(); }
    onWhenChanged: if (made && when) go()

    PauseAnimation { duration: Math.max(0, Math.min(12, root.order)) * 38 * Config.s.speed }
    ParallelAnimation {
        Anim { target: root; property: "p"; to: 1; duration: 520 * Config.s.speed }
        Anim { target: root.fade ? root.of : null; property: "opacity"; to: 1; type: Anim.Effects; duration: 260 * Config.s.speed }
    }
}
