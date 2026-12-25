import QtQuick
import qs.config
import qs.components
import qs.services

Item {
    id: root
    implicitWidth: 720 + (words_.shown ? 340 : 0)
    implicitHeight: words_.shown ? 340 : 296
    Lyrics {
        id: words_
        readonly property bool shown: Config.s.lyrics
        visible: opacity > 0; opacity: shown ? 1 : 0
        Behavior on opacity { Anim { type: Anim.Effects } }
        x: 740; width: 300; y: 8; height: root.height - 12
    }
    IconButton {
        x: 720 - width - 14; y: 8
        icon: "lyrics"; tone: Config.s.lyrics ? Theme.accentText : Theme.variant; color: Config.s.lyrics ? Theme.accent : "transparent"
        onClicked: Config.s.lyrics = !Config.s.lyrics
    }
    Cover { id: cover; x: 16; anchors.verticalCenter: parent.verticalCenter; size: 240 }
    Enter { id: coverIn; of: cover; when: false; dy: 0; zoom: 0.8 }
    Enter { id: wordsIn; of: words; when: false; order: 2; dx: 40; dy: 0; zoom: 1 }
    Component.onCompleted: if (Shell.tab === 1) { coverIn.go(); wordsIn.go(); }
    Column {
        id: words
        width: 400
        anchors { left: cover.right; leftMargin: 40; verticalCenter: parent.verticalCenter }
        spacing: 10
        component Line: Label { width: parent.width; elide: Text.ElideRight }
        Line { width: parent.width - 34; text: Media.player ? (Media.player.trackTitle || "Untitled") : "No media"; color: Theme.accent; bold: true; font { pixelSize: Theme.px(24) } }
        Line { visible: text !== ""; text: Media.player?.trackArtist ?? ""; font.pixelSize: Theme.px(15) }
        Line { visible: text !== ""; text: Media.player?.trackAlbum ?? ""; color: Theme.dim }
        Item { width: 1; height: 6 }
        Wave {
            id: wave
            width: parent.width
            value: Media.progress; moving: Media.playing
            enabled: Media.player?.canSeek ?? false
            onMoved: v => Media.seek(v * Media.player.length)
            onNudged: n => Media.skip(n * 5)
        }
        Item {
            width: parent.width; height: 16
            Label { text: Media.clock(wave.dragging ? wave.held * (Media.player?.length ?? 0) : Media.position); color: Theme.dim; font.pixelSize: Theme.px(12) }
            Label { anchors.right: parent.right; text: Media.clock(Media.player?.length); color: Theme.dim; font.pixelSize: Theme.px(12) }
        }
        Controls { full: true; anchors.horizontalCenter: parent.horizontalCenter }
    }
}
