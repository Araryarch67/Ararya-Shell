import QtQuick
import qs.config

// Tombol ikon bulat; sudutnya mengecil saat ditekan
Rectangle {
    id: root
    property string icon: ""
    property int size: 18
    property color tone: Theme.text
    property alias hovered: layer.containsMouse
    signal clicked(var mouse)
    implicitWidth: 32
    implicitHeight: 32
    color: "transparent"
    radius: layer.pressed ? 8 : height / 2
    opacity: enabled ? 1 : 0.4
    Behavior on radius { Anim { type: Anim.FastSpatial } }
    Behavior on color { CAnim {} }
    Icon { anchors.centerIn: parent; text: root.icon; size: root.size; color: root.tone; scale: layer.pressed ? 0.82 : 1; Behavior on scale { Anim { type: Anim.FastSpatial } } }
    StateLayer { id: layer; acceptedButtons: Qt.LeftButton | Qt.RightButton; tint: root.tone; onClicked: mouse => root.clicked(mouse) }
}
