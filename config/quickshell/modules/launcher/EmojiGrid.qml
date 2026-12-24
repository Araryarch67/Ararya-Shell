import QtQuick
import qs.config
import qs.components
import qs.services

// Every emoji, the ones you use first. Enter puts it into the window you came from.
Item {
    id: root
    property string filter: ""
    readonly property int columns: 11
    readonly property int count: grid.count
    readonly property var current: grid.model[grid.currentIndex] ?? null
    implicitHeight: count > 0 ? 34 + Math.min(5, Math.ceil(count / columns)) * grid.cellHeight : 88
    function step(n) {
        const to = grid.currentIndex + n;
        grid.currentIndex = Math.max(0, Math.min(count - 1, to));
    }
    function take(paste) { if (current) Emoji.use(current[0], paste); }
    onVisibleChanged: if (visible) Emoji.load()
    Component.onCompleted: if (visible) Emoji.load()

    Item {
        id: head
        width: parent.width; height: 28
        visible: root.count > 0
        Label { anchors { left: parent.left; leftMargin: 12; right: hint.left; rightMargin: 12; verticalCenter: parent.verticalCenter } elide: Text.ElideRight; text: { const n = root.current?.[1] ?? ""; return n.charAt(0).toUpperCase() + n.slice(1); } font.pixelSize: Theme.px(14) }
        Label { id: hint; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } text: "Enter types it, Shift + Enter only copies"; color: Theme.dim; font.pixelSize: Theme.px(12) }
    }
    GridView {
        id: grid
        anchors { top: head.bottom; topMargin: 6; bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
        width: cellWidth * root.columns
        cellWidth: 54; cellHeight: 50
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: Emoji.search(root.filter)
        onModelChanged: { currentIndex = 0; positionViewAtBeginning(); }
        highlightFollowsCurrentItem: false
        highlight: Rectangle {
            x: (grid.currentItem?.x ?? 0) + 2; y: grid.currentItem?.y ?? 0
            width: grid.cellWidth - 4; height: grid.cellHeight
            radius: 16
            color: Theme.selected
            Behavior on x { Anim { type: Anim.FastSpatial } }
            Behavior on y { Anim { type: Anim.FastSpatial } }
        }
        onCurrentIndexChanged: positionViewAtIndex(currentIndex, GridView.Contain)
        delegate: Item {
            id: cell
            required property var modelData
            required property int index
            width: grid.cellWidth; height: grid.cellHeight
            Text {
                anchors.centerIn: parent
                text: cell.modelData[0]
                font { family: "Noto Color Emoji"; pixelSize: 26 }
                scale: cell.GridView.isCurrentItem ? 1.2 : 1
                Behavior on scale { Anim { type: Anim.FastSpatial } }
            }
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPositionChanged: grid.currentIndex = cell.index
                onClicked: ev => Emoji.use(cell.modelData[0], !(ev.modifiers & Qt.ShiftModifier))
            }
        }
    }
}
