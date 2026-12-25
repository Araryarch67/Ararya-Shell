import QtQuick
import qs.config
import qs.components
import qs.services

// The words, moving along with the song. Press a line to go there.
Item {
    id: root
    readonly property var d: Media.lyrics
    readonly property var lines: d?.lines ?? []
    readonly property int now: {
        if (!d?.synced) return -1;
        const t = (Media.player?.position ?? 0) + 0.25; let n = -1;
        for (let i = 0; i < lines.length && lines[i].at <= t; i++) n = i;
        return n;
    }
    ListView {
        id: list
        anchors { fill: parent; bottomMargin: 22 }
        clip: true
        model: root.lines
        spacing: 10
        readonly property bool mine: moving || rest.running      // you scrolled: it waits a moment
        currentIndex: root.now
        highlightFollowsCurrentItem: false
        header: Item { width: 1; height: root.d?.synced ? list.height / 2 - 14 : 4 }
        footer: Item { width: 1; height: root.d?.synced ? list.height / 2 : 8 }
        onMovementEnded: rest.restart()
        Timer { id: rest; interval: 2500; onTriggered: list.follow() }
        function follow() { if (mine || !currentItem) return; go.to = Math.max(originY, currentItem.y + currentItem.height / 2 - height / 2); go.restart(); }
        onCurrentItemChanged: follow()
        NumberAnimation { id: go; target: list; property: "contentY"; duration: 520 * Math.max(0.01, Config.speed); easing.type: Easing.BezierSpline; easing.bezierCurve: [0.3, 0, 0.1, 1, 1, 1] }
        delegate: Label {
            id: line
            required property var modelData
            required property int index
            readonly property bool current: index === root.now
            width: list.width
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            text: modelData.text || "♪"
            bold: current
            font.pixelSize: Theme.px(16)
            color: current ? Theme.accent : root.d?.synced ? Theme.dim : Theme.variant
            opacity: !root.d?.synced || current || list.mine ? 1 : Math.max(0.35, 1 - Math.abs(index - root.now) * 0.16)
            transformOrigin: Item.Left
            scale: current ? 1 : 0.94
            Behavior on scale { Anim { type: Anim.FastSpatial } }
            Behavior on color { CAnim {} }
            Behavior on opacity { Anim { type: Anim.Effects } }
            MouseArea { anchors.fill: parent; enabled: line.modelData.at !== null && (Media.player?.canSeek ?? false); cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: { rest.stop(); Media.player.position = line.modelData.at; } }
        }
    }
    Rectangle { anchors { left: parent.left; right: parent.right; top: parent.top } height: 34; visible: list.contentY > list.originY + 4; gradient: Gradient { GradientStop { position: 0; color: Theme.base } GradientStop { position: 1; color: Qt.alpha(Theme.base, 0) } } }
    Rectangle { anchors { left: parent.left; right: parent.right; bottom: list.bottom } height: 34; visible: !list.atYEnd; gradient: Gradient { GradientStop { position: 0; color: Qt.alpha(Theme.base, 0) } GradientStop { position: 1; color: Theme.base } } }
    Label { anchors.bottom: parent.bottom; visible: root.lines.length > 0; width: parent.width; elide: Text.ElideRight; color: Theme.dim; font.pixelSize: Theme.px(11); text: (root.d?.source ?? "") + (root.d?.synced ? "" : ", without times") }
    Column {
        anchors.centerIn: parent; width: parent.width; spacing: 8
        visible: root.lines.length === 0
        Icon { id: spin; anchors.horizontalCenter: parent.horizontalCenter; text: Media.searching ? "progress_activity" : root.d?.instrumental ? "music_note" : "lyrics"; size: 28; color: Theme.dim; RotationAnimation on rotation { running: Media.searching; from: 0; to: 360; duration: 900; loops: Animation.Infinite; onRunningChanged: if (!running) spin.rotation = 0 } }
        Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; color: Theme.dim; text: Media.searching ? "Looking for the words" : root.d?.instrumental ? "Only music, no words" : root.d?.error ?? (Media.player ? "No lyrics" : "Play something") }
    }
}
