import QtQuick
import qs.config
import qs.components

// Satu baris setelan: judul dan keterangan di kiri, kontrol di kanan
Item {
    id: root
    property string title
    property string note
    default property alias control: slot.data
    width: parent?.width ?? 0
    height: Math.max(56, words.implicitHeight + 20)
    Column {
        id: words
        anchors { left: parent.left; leftMargin: 18; right: slot.left; rightMargin: 16; verticalCenter: parent.verticalCenter }
        spacing: 2
        Label { width: parent.width; text: root.title; font.pixelSize: Theme.px(14); elide: Text.ElideRight }
        Label { width: parent.width; visible: text !== ""; text: root.note; color: Theme.dim; font.pixelSize: Theme.px(12); wrapMode: Text.WordWrap }
    }
    Row { id: slot; anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter } spacing: 10 }
}
