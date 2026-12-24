import QtQuick
import qs.config
import qs.components

// Kartu berisi beberapa baris setelan
Column {
    id: root
    property string title
    default property alias rows: body.data
    width: parent?.width ?? 0
    spacing: 8
    Label { visible: root.title !== ""; leftPadding: 18; text: root.title; color: Theme.accent; bold: true }
    Rectangle {
        width: root.width
        height: body.implicitHeight + 12
        radius: 20
        color: Theme.card
        Column { id: body; y: 6; width: parent.width }
    }
}
