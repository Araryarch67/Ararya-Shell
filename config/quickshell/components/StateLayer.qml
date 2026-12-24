import QtQuick
import Quickshell.Widgets
import qs.config

// Hover and press highlight (opacities from caelestia-shell), with a ripple from where it was pressed
MouseArea {
    id: root
    property color tint: Theme.text
    property real radius: parent?.radius ?? 0
    property bool ripples: true
    // for the keyboard, see Navigator.qml
    property bool navStop: true
    property bool navFirst: false
    property var remove: null
    function press() { if (ripples) { ripple.at = Qt.point(width / 2, height / 2); ripple.active = false; ripple.active = true; } clicked(null); }
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onPressed: mouse => { if (ripples) { ripple.at = Qt.point(mouse.x, mouse.y); ripple.active = false; ripple.active = true; } }
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: root.tint
        opacity: root.pressed ? 0.12 : (root.containsMouse ? 0.08 : 0)
        Behavior on opacity { Anim { type: Anim.Effects } }
    }
    // exists only while it plays
    Loader {
        id: ripple
        property point at
        active: false
        anchors.fill: parent
        sourceComponent: ClippingRectangle {
            id: clip
            color: "transparent"
            radius: root.radius
            Rectangle {
                id: wave
                readonly property real reach: 2 * Math.hypot(Math.max(ripple.at.x, clip.width - ripple.at.x), Math.max(ripple.at.y, clip.height - ripple.at.y))
                property real grow: 0.1
                width: reach * grow; height: width; radius: width / 2
                x: ripple.at.x - width / 2; y: ripple.at.y - height / 2
                color: root.tint
                opacity: 0.16
            }
            SequentialAnimation {
                running: true
                Anim { target: wave; property: "grow"; to: 1; type: Anim.Decel; duration: 420 * Config.speed }
                PauseAnimation { duration: root.pressed ? 60 : 0 }
                Anim { target: wave; property: "opacity"; to: 0; type: Anim.Effects; duration: 260 * Config.fade }
                ScriptAction { script: Qt.callLater(() => ripple.active = false) }
            }
        }
    }
}
