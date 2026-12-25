import QtQuick
import QtMultimedia

// A moving wallpaper: silent, from the beginning again at its end
Item {
    id: root
    property url source
    property bool hold: false
    readonly property bool playing: player.playbackState === MediaPlayer.PlayingState
    property bool begun: false          // there is a picture
    signal failed(string why)
    onHoldChanged: hold ? player.pause() : player.play()
    MediaPlayer {
        id: player
        source: root.source
        videoOutput: view
        loops: MediaPlayer.Infinite
        onSourceChanged: play()
        onErrorOccurred: (error, why) => root.failed(why)
        onPositionChanged: if (!root.begun && player.position > 0) { root.begun = true; if (root.hold) player.pause(); }
    }
    VideoOutput { id: view; anchors.fill: parent; fillMode: VideoOutput.PreserveAspectCrop }
}
