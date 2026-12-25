import QtQuick
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services

// Korsel wallpaper seperti caelestia-shell (GPL-3.0): tengah penuh, samping 0.8
PathView {
    id: root
    property string filter: ""
    signal picked(string path)
    // what stands in the middle hangs on the wall a moment later, without a click
    property bool own: false            // you moved it, not the search
    function step(n) { own = true; if (n > 0) incrementCurrentIndex(); else decrementCurrentIndex(); }
    onCurrentIndexChanged: if (own) { turned = ""; Wallpapers.glance = model[currentIndex] ?? ""; settle.restart(); }
    onMovementStarted: own = true
    Timer { id: settle; interval: 250; onTriggered: if (root.moving) restart(); else { const p = root.model[root.currentIndex]; if (root.own && p && p !== Wallpapers.current) Wallpapers.choose(p); } }
    Component.onDestruction: if (settle.running && own && model[currentIndex] && model[currentIndex] !== Wallpapers.current) Wallpapers.choose(model[currentIndex])
    readonly property int itemWidth: 280 * 0.8 + 24
    readonly property int shown: {
        const n = Math.min(5, count);
        return n === 2 ? 1 : (n > 1 && n % 2 === 0 ? n - 1 : n);
    }
    property var pins: []               // as they were when the list opened, so a card does not run away while you pin it
    property string turned: ""          // the card that shows its back
    function turn(i) { const p = model[i] ?? ""; turned = turned === p ? "" : p; }
    function middle(i) { if (turned !== "" && i !== currentIndex) { own = false; currentIndex = i; } }      // the turned card, without hanging it
    model: Wallpapers.sorted(pins).filter(f => f.split("/").pop().toLowerCase().includes(filter))
    onModelChanged: Qt.callLater(() => { if (root) root.own = false; if (root) root.currentIndex = filter ? 0 : Math.max(0, model.indexOf(Wallpapers.current)); })
    Component.onCompleted: { pins = Array.from(Config.s.wallPins); Wallpapers.refresh(); }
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
        required property string modelData
        required property int index
        property bool ready: false
        Component.onCompleted: ready = true
        width: 304; height: 204
        z: PathView.z ?? 0
        scale: !ready ? 0.5 : (PathView.isCurrentItem ? 1 : (PathView.onPath ? 0.8 : 0))
        transform: Rotation { origin.x: 152; origin.y: 90; axis { x: 0; y: 1; z: 0 } angle: item.PathView.turn ?? 0 }
        opacity: ready && PathView.onPath ? 1 : 0
        Behavior on scale { Anim {} }
        Behavior on opacity { Anim { type: Anim.Effects } }
        readonly property bool flipped: root.turned === modelData
        property real side: flipped ? 180 : 0
        Behavior on side { Anim { duration: 520 * Config.speed } }
        Item {
        id: card
        readonly property string path: item.modelData
        width: parent.width; height: 182
        transform: Rotation { origin.x: 152; origin.y: 91; axis { x: 0; y: 1; z: 0 } angle: item.side }
        ClippingRectangle {
            visible: item.side < 90
            x: 12; y: 12
            width: 280; height: 157.5
            radius: 16
            color: Theme.card
            Icon { anchors.centerIn: parent; text: "image"; size: 50; color: Theme.dim }
            Image {
                anchors.fill: parent
                source: Wallpapers.url(Wallpapers.small(item.modelData))
                sourceSize: Qt.size(640, 360)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                opacity: status === Image.Ready ? 1 : 0
                Behavior on opacity { Anim { type: Anim.Effects } }
            }
        }
        Item { visible: item.side < 90; x: 12; y: 12; width: 280; height: 157
            Rectangle { visible: Wallpapers.pinned(item.modelData); anchors { right: parent.right; top: parent.top; margins: 8 } width: 26; height: 26; radius: 13; color: Qt.alpha(Theme.base, 0.82); Icon { anchors.centerIn: parent; text: "push_pin"; size: 15; filled: true; color: Theme.accent } }
            Rectangle { visible: Wallpapers.moves(item.modelData); anchors { left: parent.left; top: parent.top; margins: 8 } width: 26; height: 26; radius: 13; color: Qt.alpha(Theme.base, 0.82); Icon { anchors.centerIn: parent; text: "play_arrow"; size: 17; color: Theme.text } } }
        }
        Label {
            y: 175; x: 24; width: 256
            horizontalAlignment: Text.AlignHCenter; elide: Text.ElideMiddle
            text: item.modelData.split("/").pop()
            color: item.modelData === Wallpapers.current ? Theme.accent : Theme.text
            font.pixelSize: Theme.px(12)
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            pressAndHoldInterval: 420
            onPressAndHold: root.turn(item.index)
            onReleased: if (item.flipped) { const i = item.index; Qt.callLater(() => root?.middle(i)); }
            onClicked: { if (item.flipped) root.turned = ""; else if (item.PathView.isCurrentItem) root.picked(item.modelData); else { root.own = true; root.currentIndex = item.index; } }
            onWheel: wheel => root.step(wheel.angleDelta.y > 0 ? -1 : 1)
        }
        Item {
            width: parent.width; height: 182
            visible: item.side >= 90
            transform: Rotation { origin.x: 152; origin.y: 91; axis { x: 0; y: 1; z: 0 } angle: item.side - 180 }
            Loader { x: 12; y: 12; active: item.side > 0; sourceComponent: WallBack { path: card.path; onClose: root.turned = ""; onScrolled: n => root.step(n) } }
        }
    }
}
