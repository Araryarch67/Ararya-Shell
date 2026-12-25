import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services
import qs.modules.disks
import qs.modules.settings

// What the sites send lands here and goes nowhere else
Item {
    id: root
    readonly property var server: Web.data.services.find(s => s.id === "mail") ?? ({ on: false, port: 2525 })
    property var mails: []
    property var now: null
    property string only: ""
    readonly property var boxes: [...new Set(mails.map(m => m.who).filter(x => x))]
    function load() { Web.ask(["mail"], r => { if (!r.error) { mails = r; if (now && !r.some(m => m.id === now.id)) now = null; } }); }
    function show(m) { Web.ask(["read", m.id], r => { if (!r.error) now = r; }); }
    Component.onCompleted: load()
    Connections { target: Web; function onDataChanged() { if (Web.data.mails !== root.mails.length) root.load(); } }
    Row {
        id: top
        width: parent.width; height: 40; spacing: 10
        Btn { id: sw; implicitHeight: 40; radius: 20; main: !root.server.on; icon: root.server.on ? "stop_circle" : "play_arrow"; word: root.server.on ? "Stop" : "Start"; onClicked: Web.run(["service", root.server.on ? "stop" : "start", "mail"], "mail") }
        Label { width: parent.width - sw.width - wipe.width - 20; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; color: root.server.on ? Theme.accent : Theme.dim; text: root.server.on ? `MAIL_HOST=127.0.0.1   MAIL_PORT=${root.server.port}   MAIL_MAILER=smtp` : "Start it, and every mail your sites send stays here" }
        HoldButton { id: wipe; visible: root.mails.length > 0; width: visible ? implicitWidth : 0; implicitHeight: 40; icon: "delete"; word: "Hold to empty"; onHeld: { fill = 0; root.now = null; Web.run(["empty"]); } }
    }
    Chips { id: who; visible: root.boxes.length > 1; anchors { top: top.bottom; topMargin: visible ? 10 : 0 } height: visible ? implicitHeight : 0; width: parent.width; options: [{ name: "All", value: "" }, ...root.boxes.map(b => ({ name: b, value: b }))]; value: root.only; onPicked: v => root.only = v }
    ListView {
        id: list
        anchors { top: who.bottom; topMargin: 12; bottom: parent.bottom } width: 250
        clip: true; spacing: 6; boundsBehavior: Flickable.StopAtBounds
        model: ScriptModel { values: root.mails.filter(m => !root.only || m.who === root.only); objectProp: "id" }
        delegate: Rectangle {
            id: m
            required property var modelData
            readonly property bool on: root.now?.id === modelData.id
            width: list.width; height: 70; radius: 18; color: on ? Theme.selected : Theme.card
            Column { x: 16; width: parent.width - 32; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                Label { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: m.modelData.subject; bold: true; color: m.on ? Theme.selectedText : Theme.text }
                Label { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: "To " + m.modelData.to; font.pixelSize: Theme.px(12); color: m.on ? Theme.selectedText : Theme.variant }
                Label { width: parent.width; elide: Text.ElideRight; text: Qt.formatDateTime(new Date(m.modelData.time * 1000), "d MMM HH:mm") + (m.modelData.who ? "  \u00b7  " + m.modelData.who : ""); font.pixelSize: Theme.px(11); color: m.on ? Theme.selectedText : Theme.dim } }
            StateLayer { onClicked: root.show(m.modelData) }
        }
    }
    Rectangle {
        anchors { left: list.right; leftMargin: 12; right: parent.right; top: list.top; bottom: parent.bottom }
        visible: root.now !== null; radius: 22; color: Theme.card
        Column {
            id: head
            x: 20; y: 16; width: parent.width - 40; spacing: 4
            Label { width: parent.width; wrapMode: Text.WordWrap; textFormat: Text.PlainText; text: root.now?.subject ?? ""; bold: true; font.pixelSize: Theme.px(17) }
            Label { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: `${root.now?.sender ?? ""}  \u2192  ${root.now?.to ?? ""}`; color: Theme.dim; font.pixelSize: Theme.px(12) }
            Item { width: 1; height: 4 }
            Flow { width: parent.width; spacing: 8
                Btn { main: true; icon: "open_in_new"; word: "In the browser"; onClicked: Web.run(["show", root.now.id]) }
                Repeater { model: root.now?.links.slice(0, 2) ?? []; Btn { required property string modelData; icon: "link"; word: modelData.replace(/^https?:\/\//, "").slice(0, 28); onClicked: Qt.openUrlExternally(modelData) } }
                Label { visible: (root.now?.files.length ?? 0) > 0; height: 34; verticalAlignment: Text.AlignVCenter; text: "Attached: " + (root.now?.files.join(", ") ?? ""); color: Theme.variant } }
        }
        Flickable { id: page; anchors { top: head.bottom; topMargin: 14; bottom: parent.bottom; bottomMargin: 14 } x: 20; width: parent.width - 40; clip: true; contentHeight: words.implicitHeight; boundsBehavior: Flickable.StopAtBounds
            Label { id: words; width: page.width; wrapMode: Text.Wrap; textFormat: Text.PlainText; text: root.now?.text ?? ""; color: Theme.variant } }
    }
    Column {
        anchors.centerIn: parent; spacing: 20; visible: root.mails.length === 0
        Rara { anchors.horizontalCenter: parent.horizontalCenter; size: 96; mood: "sleep" }
        Label { anchors.horizontalCenter: parent.horizontalCenter; text: "No mail"; color: Theme.dim }
    }
}
