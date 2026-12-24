import QtQuick
import qs.config
import qs.components
import qs.services

Item {
    id: root
    implicitWidth: 720
    implicitHeight: 280
    Cover { id: cover; x: 16; anchors.verticalCenter: parent.verticalCenter; size: 240 }
    Enter { of: cover; when: Shell.tab === 1; dy: 0; zoom: 0.8 }
    Enter { of: words; when: Shell.tab === 1; order: 2; dx: 40; dy: 0; zoom: 1 }
    Column {
        id: words
        anchors { left: cover.right; leftMargin: 40; right: parent.right; rightMargin: 24; verticalCenter: parent.verticalCenter }
        spacing: 10
        component Line: Label { width: parent.width; elide: Text.ElideRight }
        Line { text: Media.player ? (Media.player.trackTitle || "Untitled") : "No media"; color: Theme.accent; bold: true; font { pixelSize: Theme.px(24) } }
        Line { visible: text !== ""; text: Media.player?.trackArtist ?? ""; font.pixelSize: Theme.px(15) }
        Line { visible: text !== ""; text: Media.player?.trackAlbum ?? ""; color: Theme.dim }
        Item { width: 1; height: 6 }
        Item {
            width: parent.width; height: 16
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width; height: 6; radius: 3; color: Theme.line
                Rectangle {
                    width: parent.width * Media.progress; height: 6; radius: 3; color: Theme.accent
                    Behavior on width { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
                }
            }
            MouseArea {
                readonly property bool navStop: true
                function nudge(n) { Media.player.position = Math.max(0, Math.min(Media.player.length, Media.player.position + n * 5)); }
                anchors.fill: parent
                enabled: Media.player?.canSeek ?? false
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => Media.player.position = mouse.x / width * Media.player.length
            }
        }
        Item {
            width: parent.width; height: 16
            Label { text: Media.clock(Media.player?.position); color: Theme.dim; font.pixelSize: Theme.px(12) }
            Label { anchors.right: parent.right; text: Media.clock(Media.player?.length); color: Theme.dim; font.pixelSize: Theme.px(12) }
        }
        Controls { anchors.horizontalCenter: parent.horizontalCenter }
    }
}
