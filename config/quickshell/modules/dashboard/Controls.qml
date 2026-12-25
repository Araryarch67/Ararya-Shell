import QtQuick
import Quickshell.Services.Mpris
import qs.config
import qs.components
import qs.services

// Connected buttons: one group, round at its ends. The one you press gets wider and pushes its neighbours.
Row {
    id: root
    property bool full: false           // also shuffle, 10 seconds back and ahead, and repeat
    property int size: full ? 48 : 40
    readonly property var p: Media.player
    spacing: 3
    readonly property int count: full ? 7 : 3

    component Part: Rectangle {
        id: part
        property int order
        property string icon
        property bool on: false
        property bool main: false
        property real wide: 1
        signal clicked()
        readonly property real inner: layer.pressed ? 5 : 9
        readonly property real outer: height / 2
        width: root.size * wide + (layer.pressed ? 12 : 0); height: root.size
        topLeftRadius: order === 0 || main || on ? outer : inner; bottomLeftRadius: topLeftRadius
        topRightRadius: order === root.count - 1 || main || on ? outer : inner; bottomRightRadius: topRightRadius
        color: main || on ? Theme.accent : Theme.selected
        opacity: enabled ? 1 : 0.38
        Behavior on width { Anim { type: Anim.FastSpatial } }
        Behavior on topLeftRadius { Anim { type: Anim.FastSpatial } }
        Behavior on topRightRadius { Anim { type: Anim.FastSpatial } }
        Behavior on color { CAnim {} }
        Behavior on opacity { Anim { type: Anim.Effects } }
        Icon { anchors.centerIn: parent; text: part.icon; size: part.main ? root.size * 0.56 : root.size * 0.45; filled: part.main; color: part.main || part.on ? Theme.accentText : Theme.selectedText }
        StateLayer { id: layer; radius: part.outer; tint: part.main || part.on ? Theme.accentText : Theme.selectedText; onClicked: part.clicked() }
    }
    Part { visible: root.full; order: 0; icon: "shuffle"; on: enabled && (root.p?.shuffle ?? false); enabled: (root.p?.shuffleSupported ?? false) && root.p.canControl; onClicked: root.p.shuffle = !root.p.shuffle }
    Part { order: root.full ? 1 : 0; icon: "skip_previous"; enabled: root.p?.canGoPrevious ?? false; onClicked: root.p.previous() }
    Part { visible: root.full; order: 2; icon: "replay_10"; enabled: root.p?.canSeek ?? false; onClicked: Media.skip(-10) }
    Part { order: root.full ? 3 : 1; main: true; wide: root.full ? 1.7 : 1.6; icon: Media.playing ? "pause" : "play_arrow"; enabled: root.p?.canTogglePlaying ?? false; onClicked: root.p.togglePlaying() }
    Part { visible: root.full; order: 4; icon: "forward_10"; enabled: root.p?.canSeek ?? false; onClicked: Media.skip(10) }
    Part { order: root.full ? 5 : 2; icon: "skip_next"; enabled: root.p?.canGoNext ?? false; onClicked: root.p.next() }
    Part {
        visible: root.full; order: 6
        readonly property int state_: root.p?.loopState ?? MprisLoopState.None
        icon: state_ === MprisLoopState.Track ? "repeat_one" : "repeat"
        on: enabled && state_ !== MprisLoopState.None
        enabled: (root.p?.loopSupported ?? false) && root.p.canControl
        onClicked: root.p.loopState = state_ === MprisLoopState.None ? MprisLoopState.Playlist : state_ === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None
    }
}
