import QtQuick
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services

// The themes, like the wallpapers: what stands in the middle is what you get, at once
PathView {
    id: root
    property string filter: ""
    signal picked(var theme)
    property bool own: false            // you moved it, not the search
    function step(n) { own = true; if (n > 0) incrementCurrentIndex(); else decrementCurrentIndex(); }
    onCurrentIndexChanged: if (own && model[currentIndex]) { Wallpapers.taste(model[currentIndex].id); settle.restart(); }
    onMovementStarted: own = true
    function take() { settle.stop(); const p = model[currentIndex]; if (own && p) Wallpapers.theme(p.id); own = false; }
    Timer { id: settle; interval: 450; onTriggered: if (root.moving) restart(); else root.take() }     // the apps follow when you stop
    Component.onDestruction: if (settle.running) take()
    readonly property int itemWidth: 280 * 0.8 + 24
    readonly property int shown: { const n = Math.min(5, count); return n === 2 ? 1 : (n > 1 && n % 2 === 0 ? n - 1 : n); }
    model: [{ id: "wallpaper", name: "From wallpaper" }, ...Wallpapers.palettes].filter(p => p.name.toLowerCase().includes(filter))
    onModelChanged: Qt.callLater(() => { if (!root) return; root.own = false; root.currentIndex = filter ? 0 : Math.max(0, model.findIndex(p => p.id === Config.s.palette)); })
    implicitWidth: Math.max(1, shown) * itemWidth + 60
    pathItemCount: Math.max(1, shown)
    cacheItemCount: 4
    snapMode: PathView.SnapToItem
    preferredHighlightBegin: 0.5
    preferredHighlightEnd: 0.5
    highlightRangeMode: PathView.StrictlyEnforceRange
    path: Path {
        startX: 30; startY: root.height / 2
        PathAttribute { name: "z"; value: 0 }
        PathAttribute { name: "turn"; value: 48 }
        PathLine { x: root.width / 2; relativeY: 0 }
        PathAttribute { name: "z"; value: 1 }
        PathAttribute { name: "turn"; value: 0 }
        PathLine { x: root.width - 30; relativeY: 0 }
        PathAttribute { name: "z"; value: 0 }
        PathAttribute { name: "turn"; value: -48 }
    }
    delegate: Item {
        id: item
        required property var modelData
        required property int index
        readonly property bool wall: modelData.id === "wallpaper"
        readonly property var c: wall ? { bg: Qt.alpha(Theme.base, 0.86), mid: Theme.card, high: Theme.line, text: Theme.text, dim: Theme.dim, accent: Theme.accent, accent2: Theme.accent2, accent3: Theme.selectedText, green: Theme.variant, red: Theme.critical } : modelData
        property bool ready: false
        Component.onCompleted: ready = true
        width: 304; height: 204
        z: PathView.z ?? 0
        scale: !ready ? 0.5 : (PathView.isCurrentItem ? 1 : (PathView.onPath ? 0.8 : 0))
        transform: Rotation { origin.x: 152; origin.y: 90; axis { x: 0; y: 1; z: 0 } angle: item.PathView.turn ?? 0 }
        opacity: ready && PathView.onPath ? 1 : 0
        Behavior on scale { Anim {} }
        Behavior on opacity { Anim { type: Anim.Effects } }
        // a small desktop in these colors
        ClippingRectangle {
            x: 12; y: 12; width: 280; height: 157.5; radius: 16
            color: item.wall ? Theme.card : item.c.mid
            border { width: 1; color: item.wall ? Theme.line : item.c.high }
            Image { anchors.fill: parent; visible: item.wall; source: item.wall ? Wallpapers.url(Wallpapers.small(Wallpapers.current)) : ""; sourceSize: Qt.size(640, 360); fillMode: Image.PreserveAspectCrop; asynchronous: true }
            Rectangle {
                width: 22; height: parent.height; color: item.c.bg
                Column { x: 7; y: 12; spacing: 6; Repeater { model: 4; Rectangle { required property int index; width: 8; height: index === 1 ? 16 : 8; radius: 4; color: index === 1 ? item.c.accent : item.c.dim } } }
            }
            Rectangle {
                x: 40; y: 18; width: 222; height: 122; radius: 12; color: item.c.bg
                border { width: 2; color: item.c.accent }
                Column {
                    x: 16; y: 16; spacing: 9
                    Repeater {
                        model: [[["accent", 26], ["text", 58]], [["accent3", 40], ["dim", 70], ["green", 24]], [["accent2", 18], ["text", 86]], [["red", 30], ["dim", 44]]]
                        Row { required property var modelData; spacing: 6; Repeater { model: parent.modelData; Rectangle { required property var modelData; width: modelData[1]; height: 7; radius: 3.5; color: item.c[modelData[0]] } } }
                    }
                }
                Row { x: 16; anchors { bottom: parent.bottom; bottomMargin: 14 } spacing: -5; Repeater { model: ["accent", "accent2", "accent3", "green", "red"]; Rectangle { required property string modelData; width: 20; height: 20; radius: 10; color: item.c[modelData]; border { width: 2; color: item.c.bg } } } }
                Rectangle { anchors { right: parent.right; bottom: parent.bottom; margins: 14 } width: 46; height: 20; radius: 10; color: item.c.accent }
            }
        }
        Label {
            y: 175; x: 24; width: 256
            horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
            text: item.modelData.name
            color: item.modelData.id === Config.s.palette ? Theme.accent : Theme.text
            font.pixelSize: Theme.px(12)
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: { if (item.PathView.isCurrentItem) root.picked(item.modelData); else { root.own = true; root.currentIndex = item.index; } }
            onWheel: wheel => root.step(wheel.angleDelta.y > 0 ? -1 : 1)
        }
    }
}
