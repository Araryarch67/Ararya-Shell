import QtQuick
import qs.config
import qs.components
import qs.services

// Rara under the player: she dances while something plays and dozes off when it stops
Item {
    id: root
    property int size: 50
    readonly property bool dancing: Media.playing
    readonly property bool moving: dancing && her.moving
    width: size * 2.6; height: size
    Rara {
        id: her
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.horizontalCenterOffset: root.sway * root.size * 0.2
        size: root.size
        mood: root.dancing ? "happy" : "sleep"
        look: Qt.point(root.sway, 0)
        rotation: root.sway * 11
        transformOrigin: Item.Bottom
    }
    property real sway: 0        // -1 left, 1 right
    SequentialAnimation on sway {
        running: root.moving; loops: Animation.Infinite
        NumberAnimation { to: 1; duration: 520; easing.type: Easing.InOutSine }
        NumberAnimation { to: -1; duration: 520; easing.type: Easing.InOutSine }
    }
    onMovingChanged: if (!moving) rest.restart()
    NumberAnimation { id: rest; target: root; property: "sway"; to: 0; duration: 300 * Config.speed; easing.type: Easing.OutCubic }
    // notes rise on both sides of her
    Repeater {
        model: root.moving ? 4 : 0
        Label {
            id: note
            required property int index
            readonly property int side: index % 2 ? 1 : -1
            property real t: 0
            text: index % 3 ? "\u266a" : "\u266b"; color: index % 2 ? Theme.variant : Theme.accent; font.pixelSize: root.size * 0.32
            x: root.width / 2 - width / 2 + side * root.size * (0.72 + 0.34 * t + 0.06 * Math.sin(t * 8))
            y: root.size * (0.62 - 0.72 * t); opacity: Math.sin(Math.PI * t); rotation: side * 14 * Math.sin(t * 6)
            SequentialAnimation on t {
                loops: Animation.Infinite
                PauseAnimation { duration: note.index * 420 }
                NumberAnimation { from: 0; to: 1; duration: 1500 }
                PauseAnimation { duration: (3 - note.index) * 420 }
            }
        }
    }
}
