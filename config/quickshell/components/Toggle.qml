import QtQuick
import qs.config

Rectangle {
    id: root
    property bool on: false
    signal toggled()
    implicitWidth: 44; implicitHeight: 24; radius: 12
    color: on ? Theme.accent : Theme.line
    opacity: enabled ? 1 : 0.4
    Behavior on color { CAnim {} }
    Rectangle {
        readonly property int d: touch.pressed ? 20 : root.on ? 18 : 12
        x: root.on ? root.width - width - (touch.pressed ? 2 : 3) : (touch.pressed ? 2 : 6)
        anchors.verticalCenter: parent.verticalCenter
        width: d; height: d; radius: d / 2
        color: root.on ? Theme.accentText : Theme.dim
        Behavior on x { Anim { type: Anim.FastSpatial } }
        Behavior on width { Anim { type: Anim.FastSpatial } }
    }
    StateLayer { id: touch; ripples: false; onClicked: root.toggled() }
}
