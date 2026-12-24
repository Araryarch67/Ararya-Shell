import QtQuick
import qs.config

// Rara with a line about what is going on
Item {
    id: root
    property alias mood: her.mood
    property string words
    property string shown: words
    implicitHeight: bubble.height + her.height + 20
    onWordsChanged: if (made) swap.restart(); else shown = words
    property bool made: false
    Component.onCompleted: made = true
    SequentialAnimation {
        id: swap
        Anim { target: bubble; property: "p"; to: 0; type: Anim.Effects; duration: 130 }
        ScriptAction { script: root.shown = root.words }
        Anim { target: bubble; property: "p"; to: 1 }
    }
    Rectangle {
        id: bubble
        property real p: 1
        width: parent.width; height: line.implicitHeight + 24; radius: 18
        color: Theme.card
        opacity: Math.min(1, p); scale: 0.85 + 0.15 * p; transformOrigin: Item.BottomLeft
        Label { id: line; x: 14; y: 12; width: parent.width - 28; wrapMode: Text.WordWrap; text: root.shown; color: Theme.variant; font.pixelSize: Theme.px(12); lineHeight: 1.12 }
        Rectangle { x: 30; y: parent.height - 6; width: 12; height: 12; rotation: 45; radius: 2; color: parent.color }
    }
    Rara { id: her; x: 12; y: bubble.height + 16; size: 46 }
}
