import QtQuick
import qs.config
import qs.components
import qs.services
import qs.modules.settings

// The way from nothing to a site in the browser, in three steps
Column {
    id: root
    signal make()
    signal add()
    readonly property int at: Web.data.need.length ? 0 : Web.data.sites.length ? 2 : 1
    width: parent?.width ?? 0; spacing: 10
    Label { width: parent.width; bottomPadding: 6; wrapMode: Text.WordWrap; color: Theme.dim; font.pixelSize: Theme.px(14); text: "Your web projects, each at its own address on this computer. Nobody else can open them, unless you share one" }
    Repeater {
        model: [
            { title: "Set it up, once", note: Web.data.need.length ? `Installs ${Web.data.need.join(", ")}. A terminal opens, shows the list and asks for your password` : "Done" },
            { title: "Make your first site", note: "A new Laravel app, WordPress and more, or a web project you already have" },
            { title: "Open it in the browser", note: "A site called blog is at blog.localhost. Change the code, and the page follows" }]
        Rectangle {
            id: step
            required property var modelData
            required property int index
            readonly property bool now: root.at === index
            readonly property bool past: root.at > index
            width: root.width; height: 92; radius: now ? 30 : 22; color: Theme.card; opacity: now || past ? 1 : 0.55
            border { width: now ? 2 : 0; color: Theme.accent }
            Enter { of: step; order: step.index; dy: 30; fade: false }
            Rectangle {
                x: 22; anchors.verticalCenter: parent.verticalCenter; width: 44; height: 44; radius: 22; color: step.now || step.past ? Theme.accent : Theme.selected
                Label { anchors.centerIn: parent; visible: !step.past; text: step.index + 1; bold: true; font.pixelSize: Theme.px(18); color: step.now ? Theme.accentText : Theme.selectedText }
                Icon { anchors.centerIn: parent; visible: step.past; text: "check"; size: 24; color: Theme.accentText }
            }
            Column {
                anchors { left: parent.left; leftMargin: 86; right: does.left; rightMargin: 16; verticalCenter: parent.verticalCenter } spacing: 3
                Label { width: parent.width; elide: Text.ElideRight; text: step.modelData.title; bold: true; font.pixelSize: Theme.px(16) }
                Label { width: parent.width; wrapMode: Text.WordWrap; text: step.modelData.note; color: Theme.dim; font.pixelSize: Theme.px(12) }
            }
            Row {
                id: does
                anchors { right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter } spacing: 8
                Btn { visible: step.now && step.index === 0; implicitHeight: 42; radius: 21; main: true; icon: Web.hint ? "hourglass_top" : "download"; word: Web.hint ? "In the terminal" : "Set it up"; onClicked: if (!Web.hint) Web.setup() }
                Btn { visible: step.now && step.index === 1; implicitHeight: 42; radius: 21; icon: "folder_open"; word: "Add a folder"; onClicked: root.add() }
                Btn { visible: step.now && step.index === 1; implicitHeight: 42; radius: 21; main: true; icon: "add"; word: "New site"; onClicked: root.make() }
            }
        }
    }
}
