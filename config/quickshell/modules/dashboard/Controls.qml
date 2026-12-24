import QtQuick
import qs.config
import qs.components
import qs.services

Row {
    id: root
    spacing: 4
    IconButton {
        implicitWidth: 40; implicitHeight: 40
        color: Theme.selected; tone: Theme.selectedText
        icon: "skip_previous"
        enabled: Media.player?.canGoPrevious ?? false
        onClicked: Media.player.previous()
    }
    IconButton {
        implicitWidth: 72; implicitHeight: 40
        color: Media.playing ? Theme.accent : Theme.surface
        tone: Media.playing ? Theme.accentText : Theme.text
        icon: Media.playing ? "pause" : "play_arrow"
        size: 22
        enabled: Media.player?.canTogglePlaying ?? false
        onClicked: Media.player.togglePlaying()
    }
    IconButton {
        implicitWidth: 40; implicitHeight: 40
        color: Theme.selected; tone: Theme.selectedText
        icon: "skip_next"
        enabled: Media.player?.canGoNext ?? false
        onClicked: Media.player.next()
    }
}
