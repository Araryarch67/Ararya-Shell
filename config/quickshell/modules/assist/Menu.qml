import QtQuick
import qs.config
import qs.components

// A small list of things to do, next to what was pressed. items: [{ icon, word, bad, run }]
Item {
    id: root
    property var items: []
    property bool on: false
    property real atX
    property real atY
    anchors.fill: parent
    visible: card.opacity > 0
    // start: its left side is where the button starts, instead of the right side where it ends
    function open(from, list, start) { const p = from.mapToItem(root, start ? 0 : from.width, from.height + 6); items = list; atX = p.x + (start ? card.width : 0); atY = p.y; on = true; }
    function close() { on = false; }
    MouseArea { anchors.fill: parent; enabled: root.on; acceptedButtons: Qt.AllButtons; onPressed: root.close(); onWheel: w => w.accepted = true }
    Rectangle {
        id: card
        width: 250; height: col.height + 14; radius: 22; color: Theme.surface
        x: Math.max(10, Math.min(root.width - width - 10, root.atX - width)); y: root.atY + height > root.height - 10 ? Math.max(10, root.atY - height - 52) : root.atY
        opacity: root.on ? 1 : 0; scale: root.on ? 1 : 0.92; transformOrigin: Item.TopRight
        Behavior on opacity { Anim { type: Anim.Effects } } Behavior on scale { Anim { type: Anim.FastSpatial } }
        MouseArea { anchors.fill: parent }
        Column {
            id: col
            x: 7; y: 7; width: parent.width - 14
            Repeater {
                model: root.items.length
                Rectangle {
                    id: row
                    required property int index
                    readonly property var i: root.items[index] ?? ({})
                    width: col.width; height: 42; radius: 16; color: "transparent"
                    Icon { x: 13; anchors.verticalCenter: parent.verticalCenter; text: row.i.icon ?? ""; size: 18; color: row.i.bad ? Theme.critical : Theme.accent }
                    Label { x: 43; width: parent.width - 54; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; text: row.i.word ?? ""; color: row.i.bad ? Theme.critical : Theme.text }
                    StateLayer { navFirst: row.index === 0; onClicked: { const f = row.i.run; root.close(); f(); } }
                }
            }
        }
    }
}
