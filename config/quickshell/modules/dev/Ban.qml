import QtQuick
import qs.config
import qs.components

// A line of words that needs attention, with buttons on the right
Rectangle {
    id: ban
    property string icon: "error"
    property string words
    property color tone: Theme.critical
    default property alias extra: side.data
    width: parent?.width ?? 0; height: visible ? Math.max(54, say.implicitHeight + 26) : 0; radius: 20
    color: Qt.alpha(tone, 0.13)
    Icon { x: 18; anchors.verticalCenter: parent.verticalCenter; text: ban.icon; size: 21; color: ban.tone }
    Label { id: say; anchors { left: parent.left; leftMargin: 52; right: side.left; rightMargin: 14; verticalCenter: parent.verticalCenter } wrapMode: Text.WordWrap; text: ban.words }
    Row { id: side; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } spacing: 8 }
}
