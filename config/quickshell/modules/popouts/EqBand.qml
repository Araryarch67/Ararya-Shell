import QtQuick
import qs.config
import qs.components
import qs.services

// Satu pita: tarik atau gulir untuk mengubah, klik dua kali untuk nol
Item {
    id: root
    required property int index
    readonly property real gain: Eq.gains[index]
    readonly property int reach: 104
    readonly property bool busy: area.pressed || area.containsMouse
    readonly property bool navStop: true
    readonly property bool navUpright: true
    readonly property int navRadius: 12
    function nudge(n) { Eq.put(index, gain + n); }
    function press() { Eq.put(index, 0); }
    implicitWidth: 34
    implicitHeight: 154

    Label {
        anchors.horizontalCenter: parent.horizontalCenter
        height: 20; verticalAlignment: Text.AlignVCenter
        text: (root.gain > 0 ? "+" : "") + root.gain
        color: root.busy ? Theme.accent : (root.gain === 0 ? Theme.dim : Theme.variant)
        font.pixelSize: Theme.px(11)
    }
    Item {
        id: track
        y: 26
        width: parent.width; height: root.reach
        readonly property real at: height / 2 * (1 - shown / Eq.most)
        property real shown: root.gain
        Behavior on shown { enabled: !area.pressed; Anim { type: Anim.Decel; duration: 260 * Config.speed } }
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 8; height: parent.height; radius: 4; color: Theme.line }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.min(track.at, track.height / 2); width: 8; height: Math.abs(track.at - track.height / 2)
            color: Theme.accent
        }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: track.at - height / 2
            width: root.busy ? 22 : 18; height: 5; radius: 2.5
            color: Theme.accent
            Behavior on width { Anim { type: Anim.FastSpatial } }
        }
    }
    Label {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
        text: Eq.bands[root.index]; color: Theme.dim; font.pixelSize: Theme.px(11)
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        function set(y) { Eq.put(root.index, (1 - (y - track.y) / track.height * 2) * Eq.most); }
        onPressed: mouse => set(mouse.y)
        onPositionChanged: mouse => { if (pressed) set(mouse.y); }
        onDoubleClicked: Eq.put(root.index, 0)
        onWheel: wheel => { if (wheel.angleDelta.y !== 0) Eq.put(root.index, root.gain + Math.sign(wheel.angleDelta.y)); }
    }
}
