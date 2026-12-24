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
    readonly property int itemWidth: 280 * 0.8 + 24
    readonly property int shown: {
        const n = Math.min(5, count);
        return n === 2 ? 1 : (n > 1 && n % 2 === 0 ? n - 1 : n);
    }
    model: Wallpapers.files.filter(f => f.split("/").pop().toLowerCase().includes(filter))
    onModelChanged: Qt.callLater(() => { if (root) root.currentIndex = filter ? 0 : Math.max(0, model.indexOf(Wallpapers.current)); })
    Component.onCompleted: Wallpapers.refresh()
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
        ClippingRectangle {
            x: 12; y: 12
            width: 280; height: 157.5
            radius: 16
            color: Theme.card
            Icon { anchors.centerIn: parent; text: "image"; size: 50; color: Theme.dim }
            Image {
                anchors.fill: parent
                source: Wallpapers.url(item.modelData)
                sourceSize: Qt.size(640, 360)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                opacity: status === Image.Ready ? 1 : 0
                Behavior on opacity { Anim { type: Anim.Effects } }
            }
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
            onClicked: item.PathView.isCurrentItem ? root.picked(item.modelData) : root.currentIndex = item.index
            onWheel: wheel => wheel.angleDelta.y > 0 ? root.decrementCurrentIndex() : root.incrementCurrentIndex()
        }
    }
}
