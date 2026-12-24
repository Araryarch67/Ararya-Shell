import QtQuick
import qs.config
import qs.components

// Judul panel dengan isi tambahan di kanan
Item {
    property string title
    default property alias extra: slot.data
    width: parent?.width ?? 0
    height: 32
    Label { anchors.verticalCenter: parent.verticalCenter; text: parent.title; bold: true; font { pixelSize: Theme.px(18) } }
    Row { id: slot; anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: 8 }
}
