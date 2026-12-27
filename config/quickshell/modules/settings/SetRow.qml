import QtQuick
import qs.config
import qs.components
import qs.services

// Satu baris setelan: judul dan keterangan di kiri, kontrol di kanan
Item {
    id: root
    property string title
    property string note
    property string pic       // a picture before the words
    default property alias control: slot.data
    width: parent?.width ?? 0
    height: Math.max(56, words.implicitHeight + 20)
    Image { id: face; visible: root.pic !== ""; x: 18; anchors.verticalCenter: parent.verticalCenter; width: 34; height: 34; source: visible ? Files.url(root.pic) : ""; sourceSize: Qt.size(68, 68); fillMode: Image.PreserveAspectFit; asynchronous: true; mipmap: true }
    Column {
        id: words
        anchors { left: parent.left; leftMargin: face.visible ? 66 : 18; right: slot.left; rightMargin: 16; verticalCenter: parent.verticalCenter }
        spacing: 2
        Label { width: parent.width; text: root.title; font.pixelSize: Theme.px(14); elide: Text.ElideRight }
        Label { width: parent.width; visible: text !== ""; text: root.note; color: Theme.dim; font.pixelSize: Theme.px(12); wrapMode: Text.WordWrap }
    }
    Row { id: slot; anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter } spacing: 10 }
}
