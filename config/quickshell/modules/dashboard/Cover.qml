import QtQuick
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services

// Sampul bulat dengan progres setengah lingkaran bergelombang di atasnya
Item {
    id: root
    property int size: 156
    width: size; height: size
    ClippingRectangle {
        anchors { fill: parent; margins: 12 }
        radius: width / 2
        color: Theme.surface
        Icon { anchors.centerIn: parent; text: "music_note"; size: root.size / 3; color: Theme.dim }
        Image {
            anchors.fill: parent
            source: Media.player?.trackArtUrl ?? ""
            sourceSize: Qt.size(400, 400)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            opacity: status === Image.Ready ? 1 : 0
            Behavior on opacity { Anim { type: Anim.Effects } }
        }
    }
    Ring {
        anchors.fill: parent
        start: -180; sweep: 180
        value: Media.progress
        wavy: Media.playing
        moving: Media.playing
        Behavior on value { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
    }
}
