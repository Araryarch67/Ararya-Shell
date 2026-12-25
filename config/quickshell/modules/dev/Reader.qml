import QtQuick
import qs.config
import qs.components
import qs.services
import qs.modules.settings

// Lies over a page: a log, the output of a helper
Rectangle {
    id: root
    property string title
    property var rows: []              // [{ head, tone, text, more }]
    property bool open: false
    property string empty: "Nothing here"
    signal again()
    property string ask: ""            // a question for the assistant about this
    anchors.fill: parent
    radius: 26; color: Theme.card; visible: opacity > 0; opacity: open ? 1 : 0; scale: open ? 1 : 0.97
    Behavior on opacity { Anim { type: Anim.Effects } } Behavior on scale { Anim {} }
    MouseArea { anchors.fill: parent; hoverEnabled: true; onWheel: w => w.accepted = true }
    Label { x: 22; y: 18; width: parent.width - 260; elide: Text.ElideRight; text: root.title; bold: true; font.pixelSize: Theme.px(16) }
    Row {
        anchors { right: parent.right; rightMargin: 14 } y: 12; spacing: 8
        Btn { visible: root.ask !== "" && root.rows.length > 0; icon: "auto_awesome"; word: "Explain it"; onClicked: Shell.help(root.ask) }
        IconButton { icon: "refresh"; onClicked: root.again() }
        IconButton { icon: "close"; onClicked: root.open = false }
    }
    ListView {
        anchors { fill: parent; topMargin: 58; leftMargin: 14; rightMargin: 14; bottomMargin: 14 }
        clip: true; spacing: 6; boundsBehavior: Flickable.StopAtBounds
        model: root.rows
        delegate: Rectangle {
            id: row
            required property var modelData
            property bool more: false
            width: ListView.view.width; height: words.implicitHeight + (modelData.head ? 20 : 4); radius: 14; color: modelData.head ? Theme.surface : "transparent"
            Column {
                id: words
                x: 14; width: parent.width - 28; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                Label { visible: !!row.modelData.head; text: row.modelData.head ?? ""; color: row.modelData.tone ?? Theme.dim; font.pixelSize: Theme.px(11); bold: true }
                Label { width: parent.width; wrapMode: Text.WrapAnywhere; textFormat: Text.PlainText; text: row.modelData.text; font.pixelSize: Theme.px(12) }
                Label { visible: row.more; width: parent.width; wrapMode: Text.WrapAnywhere; textFormat: Text.PlainText; text: row.modelData.more ?? ""; font.pixelSize: Theme.px(11); color: Theme.dim }
            }
            StateLayer { enabled: !!row.modelData.more; onClicked: row.more = !row.more }
        }
    }
    Label { anchors.centerIn: parent; visible: root.rows.length === 0; text: root.empty; color: Theme.dim }
}
