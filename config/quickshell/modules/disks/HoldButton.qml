import QtQuick
import qs.config
import qs.components

// Has to be held until it is full, so a stray click never starts it
Rectangle {
    id: root
    property string word
    property string icon: "warning"
    property real fill: 0
    signal held()
    readonly property bool navStop: true
    property bool key: false                // held with the keyboard
    function press() { key = true; back.stop(); up.start(); }
    function letGo() { if (!key) return; key = false; if (fill < 1) { up.stop(); back.start(); } }
    onActiveFocusChanged: if (!activeFocus) letGo()
    readonly property bool down: touch.pressed || key
    implicitWidth: line.implicitWidth + 44; implicitHeight: 46; radius: down ? 14 : 23
    color: Theme.surface
    clip: true
    scale: down ? 0.97 : 1
    Behavior on radius { Anim { type: Anim.FastSpatial } }
    Behavior on scale { Anim { type: Anim.FastSpatial } }
    Rectangle { width: parent.width * root.fill; height: parent.height; radius: root.radius; color: Theme.critical }
    Row {
        id: line
        anchors.centerIn: parent; spacing: 8
        Icon { anchors.verticalCenter: parent.verticalCenter; text: root.icon; size: 19; color: root.fill > 0.5 ? Theme.base : Theme.critical }
        Label { anchors.verticalCenter: parent.verticalCenter; text: root.word; bold: true; color: root.fill > 0.5 ? Theme.base : Theme.critical }
    }
    NumberAnimation { id: up; target: root; property: "fill"; to: 1; duration: 1300 * (1 - root.fill) + 1; onFinished: { root.key = false; root.held(); } }
    Anim { id: back; target: root; property: "fill"; to: 0; type: Anim.Decel; duration: 300 }
    MouseArea { id: touch; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onPressed: { back.stop(); up.start(); } onReleased: if (root.fill < 1) { up.stop(); back.start(); } onCanceled: { up.stop(); back.start(); } }
}
