import QtQuick
import qs.config

// Baris daftar: ikon, judul, keterangan, dan ikon di ujung
Rectangle {
    id: root
    property string icon
    property string title
    property string note
    property string end
    property bool selected: false
    property bool busy: false
    signal clicked()
    implicitHeight: 46
    radius: 14
    color: selected ? Theme.selected : "transparent"
    Behavior on color { CAnim {} }
    readonly property color fg: selected ? Theme.selectedText : Theme.text

    Icon { id: ico; x: 12; anchors.verticalCenter: parent.verticalCenter; text: root.icon; size: 20; color: root.selected ? root.fg : Theme.variant }
    Column {
        anchors { left: ico.right; leftMargin: 12; right: tail.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
        Label { width: parent.width; elide: Text.ElideRight; text: root.title; color: root.fg }
        Label { width: parent.width; elide: Text.ElideRight; visible: text !== ""; text: root.note; color: root.selected ? root.fg : Theme.dim; font.pixelSize: Theme.px(11) }
    }
    Icon {
        id: tail
        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
        width: text === "" ? 0 : implicitWidth
        text: root.busy ? "progress_activity" : root.end
        size: 17
        color: root.selected ? root.fg : Theme.dim
        RotationAnimation on rotation { running: root.busy; from: 0; to: 360; duration: 900; loops: Animation.Infinite; onRunningChanged: if (!running) tail.rotation = 0 }
    }
    StateLayer { tint: root.fg; onClicked: root.clicked() }
}
