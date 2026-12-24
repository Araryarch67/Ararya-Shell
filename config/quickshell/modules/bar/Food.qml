import QtQuick
import qs.config
import qs.components

// Titik makanan: mengecil saat dilewati Pac-Man, tumbuh lagi sesudahnya
Rectangle {
    id: food
    property real at
    property real pacAt
    property bool wanted: true
    property bool eaten: false
    readonly property bool near: Math.abs(pacAt - at) < 13
    onNearChanged: if (near) { grow.stop(); eaten = true; } else grow.restart();
    Component.onCompleted: eaten = near
    Timer { id: grow; interval: 500; onTriggered: food.eaten = false }
    x: ((parent?.width ?? 0) - width) / 2
    y: at - height / 2
    height: width
    radius: width / 2
    color: Theme.dim
    scale: wanted && !eaten ? 1 : 0
    Behavior on scale { Anim { type: Anim.Effects } }
}
