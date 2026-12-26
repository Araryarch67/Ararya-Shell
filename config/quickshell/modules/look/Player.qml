import QtQuick
import QtMultimedia
import qs.config
import qs.components

// Video and music in the look window. Its own file, so the player is only loaded for those
Item {
    id: root
    readonly property var f: parent?.f ?? ({})
    function url(p) { return p ? "file://" + p.split("/").map(encodeURIComponent).join("/") : ""; }
    function toggle() { player.playbackState === MediaPlayer.PlayingState ? player.pause() : player.play(); }
    function clock(ms) { const s = Math.floor(ms / 1000), m = Math.floor(s / 60); return `${m}:${String(s % 60).padStart(2, "0")}`; }
    MediaPlayer { id: player; source: root.url(root.f.path); videoOutput: view; audioOutput: AudioOutput {} onSourceChanged: play(); Component.onCompleted: play() }
    VideoOutput { id: view; visible: root.f.kind === "video"; anchors { fill: parent; margins: 10; bottomMargin: 62 } fillMode: VideoOutput.PreserveAspectFit }
    Column {
        visible: root.f.kind === "audio"; anchors { centerIn: parent; verticalCenterOffset: -30 } spacing: 14
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter; width: 280; height: 280; radius: 24; color: Theme.surface; clip: true
            Icon { visible: !cover.visible; anchors.centerIn: parent; text: "music_note"; size: 96; color: Theme.dim }
            Image { id: cover; visible: status === Image.Ready; anchors.fill: parent; fillMode: Image.PreserveAspectCrop; source: root.url(root.f.cover ?? ""); cache: false }
        }
        Label { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.f.title || root.f.name || ""; bold: true; font.pixelSize: Theme.px(18) }
        Label { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.f.by ?? ""; color: Theme.dim }
    }
    Label { visible: player.error !== MediaPlayer.NoError; anchors.centerIn: parent; text: "This can not be played here"; color: Theme.critical }
    Row {
        id: bar
        anchors { bottom: parent.bottom; bottomMargin: 12; horizontalCenter: parent.horizontalCenter } spacing: 12
        IconButton { icon: player.playbackState === MediaPlayer.PlayingState ? "pause" : "play_arrow"; tone: Theme.accent; onClicked: root.toggle() }
        Label { anchors.verticalCenter: parent.verticalCenter; text: root.clock(player.position); color: Theme.dim; font.pixelSize: Theme.px(12) }
        Item {
            width: Math.max(200, root.width - 260); height: 36
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 6; radius: 3; color: Theme.line }
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width * (player.duration > 0 ? player.position / player.duration : 0); height: 6; radius: 3; color: Theme.accent }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; function go(x) { player.position = Math.max(0, Math.min(1, x / width)) * player.duration; } onPressed: m => go(m.x); onPositionChanged: m => go(m.x) }
        }
        Label { anchors.verticalCenter: parent.verticalCenter; text: root.clock(player.duration); color: Theme.dim; font.pixelSize: Theme.px(12) }
    }
}
