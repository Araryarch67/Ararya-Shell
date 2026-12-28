import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services
import qs.modules.apps
import qs.modules.settings
import qs.modules.dialogs

// Ararya Phone: files, clipboard and notifications between phone and computer
AppWindow {
    id: win
    title: "Ararya Phone"
    onQuit: Shell.phone = false
    Component.onCompleted: { Phone.note = ""; Phone.error = ""; Phone.refresh(); }
    pages: [{ name: "Devices", icon: "smartphone", body: devices }]
    mood: Phone.error ? "worry" : Phone.busy ? "work" : Phone.near.length ? "happy" : "idle"
    says: Phone.error || Phone.note || (Phone.missing ? "I need KDE Connect to talk to phones." : !Phone.on ? "Shall I open the line? Your phone can find this computer then." : Phone.near.length ? `${Phone.near[0].name} is on the line.` : Phone.list.some(d => d.asks) ? "Somebody is calling. Check that the code is the same on both." : "Install KDE Connect on the phone, on the same Wi-Fi.")
    heading: [ Label { anchors.verticalCenter: parent?.verticalCenter; visible: Phone.on && Phone.name !== ""; color: Theme.dim; text: `This computer is ${Phone.name}`; font.pixelSize: Theme.px(12) } ]

    Component {
        id: devices
        Item {
            id: page
            Column {
                id: top
                width: parent.width; spacing: 12
                Rectangle {
                    width: parent.width; height: 74; radius: 24; color: Theme.card
                    Column {
                        x: 22; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                        Label { text: Phone.missing ? "KDE Connect is not installed" : "Connect phones"; font.pixelSize: Theme.px(14) }
                        Label { color: Theme.dim; font.pixelSize: Theme.px(12); text: Phone.missing ? `It is a small package from ${Updates.distro}` : "Devices on the same network can see this computer. Only paired ones can do anything" }
                    }
                    Toggle { visible: !Phone.missing; anchors { right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter } on: Phone.on; onToggled: Phone.set(!Phone.on) }
                    Btn { visible: Phone.missing; anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter } main: true; icon: "download"; word: "Install"; onClicked: Jobs.install("KDE Connect", ["kdeconnect", "sshfs"]) }
                }
            }
            ListView {
                id: list
                anchors { top: top.bottom; topMargin: 14; bottom: parent.bottom; left: parent.left; right: parent.right }
                clip: true; spacing: 12; boundsBehavior: Flickable.StopAtBounds
                model: ScriptModel { values: Phone.on ? Phone.list : []; objectProp: "id" }
                delegate: Rectangle {
                    id: dev
                    required property var modelData
                    required property int index
                    readonly property bool live: modelData.paired && modelData.near
                    width: list.width; height: live ? 262 : 84; radius: 26; color: drop.containsDrag ? Theme.selected : Theme.card; clip: true
                    Behavior on height { Anim {} }
                    Behavior on color { CAnim {} }
                    Enter { of: dev; order: dev.index; dy: 34; fade: false }
                    DropArea { id: drop; anchors.fill: parent; enabled: dev.live; keys: ["text/uri-list"]; onDropped: ev => { const f = ev.urls.map(u => decodeURIComponent(String(u))).filter(u => u.startsWith("file://")).map(u => u.slice(7)); if (f.length) Phone.run("send", [dev.modelData.id, ...f]); } }
                    Rectangle { x: 18; y: 18; width: 48; height: 48; radius: 16; color: Theme.surface; Icon { anchors.centerIn: parent; size: 24; color: dev.live ? Theme.accent : Theme.dim; text: ({ tablet: "tablet", desktop: "desktop_windows", laptop: "laptop", tv: "tv" })[dev.modelData.type] ?? "smartphone" } }
                    Column {
                        x: 84; y: 21; width: parent.width - 330; spacing: 2
                        Label { width: parent.width; elide: Text.ElideRight; text: dev.modelData.name; bold: true; font.pixelSize: Theme.px(16) }
                        Label { color: Theme.dim; font.pixelSize: Theme.px(12); text: dev.modelData.key ? `Code: ${dev.modelData.key}` : dev.live ? (dev.modelData.battery >= 0 ? `${dev.modelData.battery}% battery` + (dev.modelData.charging ? ", charging" : "") + (dev.modelData.signal >= 0 ? `, signal ${dev.modelData.signal} of 4` : "") : "Connected") : dev.modelData.paired ? "Not here" : "Found on this network" }
                    }
                    Row {
                        anchors { right: parent.right; rightMargin: 18 } y: 25; spacing: 8
                        Btn { visible: dev.modelData.asks; word: "Refuse"; onClicked: Phone.run("refuse", [dev.modelData.id]) }
                        Btn { visible: dev.modelData.asks; main: true; word: "Accept"; onClicked: Phone.run("accept", [dev.modelData.id]) }
                        Btn { visible: !dev.modelData.paired && !dev.modelData.asks; main: !dev.modelData.asked; icon: "link"; word: dev.modelData.asked ? "Waiting for the phone" : "Pair"; onClicked: if (!dev.modelData.asked) Phone.run("pair", [dev.modelData.id]) }
                        Btn { id: part; property bool sure: false; visible: dev.modelData.paired; icon: "link_off"; danger: sure; word: sure ? "Yes, forget it" : "Forget"; onClicked: if (sure) { sure = false; Phone.run("unpair", [dev.modelData.id]); } else { sure = true; calm.restart(); } Timer { id: calm; interval: 4000; onTriggered: part.sure = false } }
                    }
                    Row {
                        id: acts
                        x: 18; y: 84; width: parent.width - 36; spacing: 10; opacity: dev.live ? 1 : 0
                        Repeater {
                            model: [{ i: "upload_file", w: "Send files", f: () => { pick.to = dev.modelData.id; pick.open(); } }, { i: "content_paste_go", w: "Send clipboard", f: () => Phone.run("clipboard", [dev.modelData.id]) },
                                { i: "folder_open", w: "Look at files", f: () => Phone.run("browse", [dev.modelData.id]) }, { i: "notifications_active", w: "Make it ring", f: () => Phone.run("ring", [dev.modelData.id]) }]
                            Rectangle {
                                id: act
                                required property var modelData
                                width: (acts.width - 30) / 4; height: 74; radius: 20; color: Theme.surface
                                Column { anchors.centerIn: parent; spacing: 5
                                    Icon { anchors.horizontalCenter: parent.horizontalCenter; text: act.modelData.i; size: 22; color: Theme.accent }
                                    Label { anchors.horizontalCenter: parent.horizontalCenter; text: act.modelData.w; font.pixelSize: Theme.px(12) } }
                                StateLayer { enabled: !Phone.busy; onClicked: act.modelData.f() }
                            }
                        }
                    }
                    Field { id: say; x: 18; y: 170; width: parent.width - 36 - 98; implicitHeight: 40; radius: 20; visible: dev.live; hint: "A link or a note for the phone"; onAccepted: t => { if (t.trim()) { Phone.run("text", [dev.modelData.id, t.trim()]); text = ""; } } }
                    Btn { anchors { right: parent.right; rightMargin: 18 } y: 170; implicitHeight: 40; radius: 20; visible: dev.live; icon: "send"; word: "Send"; onClicked: if (say.text.trim()) { Phone.run("text", [dev.modelData.id, say.text.trim()]); say.text = ""; } }
                    Label { x: 22; y: 226; visible: dev.live; text: "Or drop files on this card. Its notifications appear here, next to your own"; color: Theme.dim; font.pixelSize: Theme.px(12) }
                }
            }
            Column {
                anchors { centerIn: list } spacing: 20; visible: Phone.on && !Phone.missing && Phone.list.length === 0
                Rara { anchors.horizontalCenter: parent.horizontalCenter; size: 96; mood: "work" }
                Label { anchors.horizontalCenter: parent.horizontalCenter; text: "Listening for devices"; color: Theme.dim }
                Btn { anchors.horizontalCenter: parent.horizontalCenter; icon: "refresh"; word: "Call again"; onClicked: Phone.run("refresh") }
            }
            FileDialog { id: pick; property string to; fileMode: FileDialog.OpenFiles; title: "Send to phone"; onAccepted: Phone.run("send", [to, ...selectedFiles.map(u => decodeURIComponent(String(u)).replace("file://", ""))]) }
        }
    }
}
