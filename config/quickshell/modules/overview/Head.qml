import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services

// Above the workspaces: the time, what you look for, and the music
Item {
    id: root
    property string find
    property int hits: 0
    property int windows: 0
    property int busy: 0
    signal wipe()
    SystemClock { id: clock; precision: SystemClock.Minutes }
    Row {
        x: 80; anchors.verticalCenter: parent.verticalCenter
        spacing: 16
        Label { anchors.verticalCenter: parent.verticalCenter; text: Qt.formatTime(clock.date, "HH:mm"); bold: true; font.pixelSize: Theme.px(38) }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Label { text: Qt.locale("en_US").toString(clock.date, "dddd, d MMMM"); font.pixelSize: Theme.px(13) }
            Label { text: `${root.windows} ${root.windows === 1 ? "window" : "windows"} on ${root.busy} ${root.busy === 1 ? "workspace" : "workspaces"}`; color: Theme.variant; font.pixelSize: Theme.px(12) }
        }
    }
    Rectangle {
        anchors.centerIn: parent
        width: Math.min(420, root.width * 0.3); height: 46; radius: 23
        color: Qt.alpha(Theme.card, 0.95)
        border { width: root.find ? 2 : 0; color: Theme.accent }
        Icon { id: glass; x: 16; anchors.verticalCenter: parent.verticalCenter; text: "search"; size: 20; color: Theme.accent }
        Label {
            anchors { left: glass.right; leftMargin: 12; right: count.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
            elide: Text.ElideLeft
            text: root.find || "Type to find a window"
            color: root.find ? Theme.text : Theme.dim
            font.pixelSize: Theme.px(14)
        }
        Label { id: count; anchors { right: parent.right; rightMargin: root.find ? 46 : 16; verticalCenter: parent.verticalCenter } text: !root.find ? "" : root.hits ? root.hits : "Not open"; color: Theme.variant; font.pixelSize: Theme.px(12) }
        IconButton { visible: root.find !== ""; anchors { right: parent.right; rightMargin: 7; verticalCenter: parent.verticalCenter } icon: "close"; onClicked: root.wipe() }
    }
    Rectangle {
        visible: !!Media.player && !!Media.player.trackTitle
        anchors { right: parent.right; rightMargin: 80; verticalCenter: parent.verticalCenter }
        width: Math.min(300, root.width * 0.22); height: 46; radius: 23
        color: Qt.alpha(Theme.card, 0.95)
        Rectangle {
            x: 6; anchors.verticalCenter: parent.verticalCenter
            width: 34; height: 34; radius: Media.playing ? 11 : 17
            color: Theme.accent
            Behavior on radius { Anim { type: Anim.FastSpatial } }
            Icon { anchors.centerIn: parent; text: Media.playing ? "pause" : "play_arrow"; size: 20; filled: true; color: Theme.accentText }
            StateLayer { tint: Theme.accentText; onClicked: Media.player?.togglePlaying() }
        }
        Column {
            x: 52; width: parent.width - 52 - 44; anchors.verticalCenter: parent.verticalCenter
            Label { width: parent.width; elide: Text.ElideRight; text: Media.player?.trackTitle ?? ""; font.pixelSize: Theme.px(12) }
            Label { width: parent.width; elide: Text.ElideRight; visible: text !== ""; text: Media.player?.trackArtist ?? ""; color: Theme.variant; font.pixelSize: Theme.px(11) }
        }
        IconButton { anchors { right: parent.right; rightMargin: 7; verticalCenter: parent.verticalCenter } icon: "skip_next"; size: 20; enabled: Media.player?.canGoNext ?? false; onClicked: Media.player?.next() }
    }
}
