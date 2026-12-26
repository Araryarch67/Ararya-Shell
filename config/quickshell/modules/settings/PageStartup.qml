import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services

// The apps that start when you log in
Column {
    id: root
    spacing: 18
    property string adding: ""          // app, command
    property string sure: ""
    readonly property var mine: Startup.list.filter(a => !a.system)
    readonly property var others: Startup.list.filter(a => a.system)
    Component.onCompleted: Startup.refresh()

    component Entry: Item {
        id: row
        required property var modelData
        width: root.width; height: 60
        IconImage { id: pic; x: 18; anchors.verticalCenter: parent.verticalCenter; implicitSize: 30; source: row.modelData.icon.startsWith("/") ? "file://" + row.modelData.icon : Quickshell.iconPath(row.modelData.icon, "application-x-executable") }
        Column {
            anchors { left: pic.right; leftMargin: 14; right: ends.left; rightMargin: 14; verticalCenter: parent.verticalCenter }
            spacing: 2
            Label { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: row.modelData.name; font.pixelSize: Theme.px(14) }
            Label { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: row.modelData.missing ? "Its program is not installed any more" : row.modelData.note || row.modelData.exec; color: row.modelData.missing ? Theme.critical : Theme.dim; font.pixelSize: Theme.px(12) }
        }
        Row {
            id: ends
            anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
            spacing: 10
            Btn { visible: row.modelData.mine && root.sure === row.modelData.id; danger: true; icon: "delete"; word: "Take off the list"; onClicked: { root.sure = ""; Startup.run("remove", row.modelData.id); } }
            IconButton { visible: row.modelData.mine; anchors.verticalCenter: parent.verticalCenter; icon: root.sure === row.modelData.id ? "close" : "delete"; size: 18; tone: Theme.dim; onClicked: root.sure = root.sure === row.modelData.id ? "" : row.modelData.id }
            Toggle { anchors.verticalCenter: parent.verticalCenter; on: row.modelData.on; onToggled: Startup.run(on ? "off" : "on", row.modelData.id) }
        }
    }

    Group {
        title: "When you log in"
        Repeater { model: ScriptModel { values: root.mine; objectProp: "id" } Entry {} }
        SetRow {
            title: root.mine.length ? "Add another" : "Nothing yet"; note: root.mine.length ? "It starts the next time you log in" : "Choose an app that should be there every time"
            Btn { main: root.adding === ""; icon: root.adding === "app" ? "close" : "add"; word: root.adding === "app" ? "Close" : "App"; onClicked: root.adding = root.adding === "app" ? "" : "app" }
            Btn { icon: root.adding === "command" ? "close" : "terminal"; word: root.adding === "command" ? "Close" : "Command"; onClicked: root.adding = root.adding === "command" ? "" : "command" }
        }
        Column {
            visible: root.adding === "app"; x: 18; width: root.width - 36; spacing: 8; bottomPadding: 12
            Field { id: find; width: parent.width; hint: "Search your apps"; onVisibleChanged: if (visible) { text = ""; take(); } onSent: if (apps.count) root.put(apps.model[0]) }
            ListView {
                id: apps
                width: parent.width; height: 260; clip: true; boundsBehavior: Flickable.StopAtBounds
                model: root.adding !== "app" ? [] : DesktopEntries.applications.values.filter(e => !e.noDisplay && !Startup.list.some(a => a.id === e.id + ".desktop") && (e.name + " " + e.genericName).toLowerCase().includes(find.text.trim().toLowerCase())).sort((a, b) => a.name.localeCompare(b.name))
                delegate: Item {
                    id: app
                    required property var modelData
                    width: ListView.view?.width ?? 0; height: 44
                    IconImage { x: 12; anchors.verticalCenter: parent.verticalCenter; implicitSize: 24; source: Quickshell.iconPath(app.modelData.icon, "application-x-executable") }
                    Label { x: 48; width: parent.width - 60; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; text: app.modelData.name }
                    StateLayer { radius: 14; onClicked: root.put(app.modelData) }
                }
            }
        }
        Column {
            visible: root.adding === "command"; x: 18; width: root.width - 36; spacing: 8; bottomPadding: 12
            Field { id: named; width: parent.width; hint: "Name, like Sync notes"; onVisibleChanged: if (visible) take(); onSent: line.take() }
            Field { id: line; width: parent.width; hint: "Command, like syncthing --no-browser"; onSent: put.clicked() }
            Btn { id: put; main: true; icon: "add"; word: "Add"; onClicked: if (named.text.trim() && line.text.trim()) { Startup.run("command", named.text, line.text); named.text = ""; line.text = ""; root.adding = ""; } }
        }
    }
    function put(e) { adding = ""; Startup.run("add", e.id + ".desktop"); }
    Label { visible: Startup.error !== ""; leftPadding: 18; width: root.width - 18; wrapMode: Text.Wrap; color: Theme.critical; text: Startup.error }
    Group {
        visible: root.others.length > 0
        title: "From installed programs"
        Repeater { model: ScriptModel { values: root.others; objectProp: "id" } Entry {} }
    }
    Label { visible: root.others.length > 0 && !Startup.managed; leftPadding: 18; width: root.width - 18; wrapMode: Text.WordWrap; color: Theme.dim; font.pixelSize: Theme.px(12); text: "These are made for desktops without a shell like this one. Bluetooth, Wi-Fi and printers are in Settings already, so they stay off until you want them." }
    Group { title: "More"; SetRow { title: "Commands of Hyprland"; note: "The shell itself, the lock timer and what you added there"; Btn { icon: "water_drop"; word: "Open"; onClicked: { Shell.hyprSection = "autostart"; Shell.settingsPage = "hyprland"; } } } }
}
