import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services
import qs.modules.apps
import qs.modules.disks
import qs.modules.settings
import qs.modules.dialogs

// Ararya Backup: your files on another disk, and a way to get them back
AppWindow {
    id: win
    title: "Ararya Backup"
    onQuit: Shell.backup = false
    readonly property var d: Backup.data
    Component.onCompleted: Backup.refresh()
    pages: d.set ? [{ name: "Backup", icon: "backup", body: home }, { name: "Get back", icon: "settings_backup_restore", body: browse }] : [{ name: "Set up", icon: "backup", body: setup }]
    mood: Backup.busy ? "work" : Backup.error || d.error ? "worry" : d.set && d.last ? "happy" : "idle"
    says: Backup.running ? (Backup.tidy ? "Tidying the oldest save files" : "Copying your things to the vault")
        : Backup.error || d.error || (!d.set ? "If this machine dies tonight, what do you lose? Let us make that nothing." : page === 1 ? "Pick a day, find your file. I put a copy in Restored and touch nothing else."
        : !Backup.here ? "The vault is not connected. Plug it in and I do the rest." : d.last ? "Your things are safe in the vault." : "Ready for the first backup.")
    function when(t) { return Qt.formatDateTime(new Date(t), "ddd d MMM, HH:mm"); }

    Component {
        id: setup
        Item {
            id: su
            property string uuid: ""
            readonly property var disk: win.d.disks.find(x => x.uuid === uuid) ?? null
            readonly property bool fits: one.text.length >= 8 && (disk?.used || one.text === two.text)
            function go() { if (fits && !Backup.busy) Backup.go("setup", [uuid], one.text); }
            Column {
                width: parent.width; spacing: 12
                Rectangle {
                    visible: !win.d.restic
                    width: parent.width; height: 74; radius: 24; color: Theme.card
                    Label { x: 22; anchors.verticalCenter: parent.verticalCenter; text: "Backups need the package restic" }
                    Btn { anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter } main: true; icon: "download"; word: "Install"; onClicked: Jobs.install("restic, for backups", ["restic"]) }
                }
                Label { text: "Where should they go?"; bold: true; color: Theme.accent }
                Repeater {
                    model: win.d.disks
                    Rectangle {
                        id: disk
                        required property var modelData
                        required property int index
                        readonly property bool on: su.uuid === modelData.uuid
                        width: parent.width; height: 70; radius: 22; color: on ? Theme.selected : Theme.card
                        Behavior on color { CAnim {} }
                        Enter { of: disk; order: disk.index; dy: 30; fade: false }
                        Icon { x: 22; anchors.verticalCenter: parent.verticalCenter; size: 24; text: disk.modelData.away ? "usb" : "hard_drive"; color: disk.on ? Theme.selectedText : Theme.accent }
                        Column {
                            x: 64; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                            Label { text: disk.modelData.name; font.pixelSize: Theme.px(15); color: disk.on ? Theme.selectedText : Theme.text }
                            Label { color: disk.on ? Theme.selectedText : Theme.dim; font.pixelSize: Theme.px(12); text: disk.modelData.used ? "Has backups already. Open them with their password" : disk.modelData.at ? `${Backup.size(disk.modelData.free)} free of ${Backup.size(disk.modelData.size)}` : `${Backup.size(disk.modelData.size)}, not opened yet` }
                        }
                        StateLayer { onClicked: su.uuid = disk.on ? "" : disk.modelData.uuid }
                        Btn { visible: !disk.modelData.at; anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } word: "Open"; onClicked: Backup.go("mount", [disk.modelData.uuid]) }
                    }
                }
                Rectangle {
                    visible: win.d.disks.length === 0
                    width: parent.width; height: 160; radius: 26; color: Theme.card
                    Column { anchors.centerIn: parent; spacing: 8
                        Icon { anchors.horizontalCenter: parent.horizontalCenter; text: "usb"; size: 40; color: Theme.accent }
                        Label { anchors.horizontalCenter: parent.horizontalCenter; text: "Connect an external disk"; font.pixelSize: Theme.px(16) }
                        Label { anchors.horizontalCenter: parent.horizontalCenter; text: "It shows up here by itself. What is on it stays"; color: Theme.dim; font.pixelSize: Theme.px(12) } }
                }
                Column {
                    visible: !!su.disk?.at; width: parent.width; spacing: 12
                    Label { text: su.disk?.used ? "The password of these backups" : "Choose a password"; bold: true; color: Theme.accent }
                    Row {
                        spacing: 10
                        Field { id: one; width: 250; implicitHeight: 40; radius: 20; echoMode: TextInput.Password; hint: "At least 8 characters"; Keys.onReturnPressed: su.go() }
                        Field { id: two; visible: !su.disk?.used; width: 250; implicitHeight: 40; radius: 20; echoMode: TextInput.Password; hint: "Once more"; wrong: text !== "" && text !== one.text; Keys.onReturnPressed: su.go() }
                        Btn { implicitHeight: 40; radius: 20; main: true; icon: "lock"; word: Backup.doing === "setup" ? "One moment" : su.disk?.used ? "Open" : "Start backups"; opacity: su.fits && !Backup.busy ? 1 : 0.5; onClicked: su.go() }
                    }
                    Label { width: parent.width; wrapMode: Text.WordWrap; lineHeight: 1.2; color: Theme.dim; font.pixelSize: Theme.px(12)
                        text: "Write it down somewhere that is not this computer. Without it nobody can open the backups, not even you. This computer keeps it in a file only you can read, so backups can run by themselves." }
                }
            }
        }
    }

    Component {
        id: home
        Flickable {
            contentHeight: rows.height + 16; clip: true; boundsBehavior: Flickable.StopAtBounds
            Column {
            id: rows; width: parent.width; spacing: 12
            Rectangle {
                width: parent.width; height: 168; radius: 28; color: Theme.card
                Item {
                    x: 26; width: 116; height: 116; anchors.verticalCenter: parent.verticalCenter
                    Ring { anchors.fill: parent; stroke: 9; wavy: Backup.running; moving: Backup.running; value: Backup.running ? Backup.part : win.d.last ? 1 : 0; Behavior on value { Anim { type: Anim.Decel; duration: 500 } } }
                    Label { visible: Backup.running; anchors.centerIn: parent; text: Math.round(Backup.part * 100) + "%"; bold: true; font.pixelSize: Theme.px(22) }
                    Icon { visible: !Backup.running; anchors.centerIn: parent; text: win.d.last ? "check" : "backup"; size: 40; color: Theme.accent }
                }
                Column {
                    x: 170; width: parent.width - x - 200; anchors.verticalCenter: parent.verticalCenter; spacing: 5
                    Label { width: parent.width; elide: Text.ElideRight; bold: true; font.pixelSize: Theme.px(21); text: Backup.running ? (Backup.tidy ? "Clearing old backups" : "Backing up") : win.d.last ? win.when(win.d.last * 1000) : "No backup yet" }
                    Label { width: parent.width; elide: Text.ElideRight; color: Theme.dim; text: `${win.d.name}, ` + (Backup.here ? `${Backup.size(win.d.disk.free)} free` : "not connected") }
                    Label { visible: win.d.size > 0; color: Theme.dim; font.pixelSize: Theme.px(12); text: `${Backup.size(win.d.size)} protected` }
                }
                Btn { anchors { right: parent.right; rightMargin: 24; verticalCenter: parent.verticalCenter } implicitHeight: 46; radius: 23; main: true; icon: "backup"; word: "Back up now"; opacity: Backup.here && !Backup.busy ? 1 : 0.5; onClicked: if (Backup.here) Backup.run() }
            }
            SetToggle { title: "Every day by itself"; note: "When the disk is connected and the battery is above 30%. Kept: one a day for a week, one a week for five weeks, one a month for a year"; key: "backupAuto" }
            SetRow { title: "Left out"; note: "Caches, node_modules and other builds, the Trash, games and virtual machines" + ((win.d.skip ?? []).length ? ". And: " + win.d.skip.map(p => "~" + p.slice(Quickshell.env("HOME").length)).join(", ") : "")
                Btn { visible: (win.d.skip ?? []).length > 0; icon: "undo"; word: "Take the last back in"; onClicked: Backup.go("skip", [win.d.skip[win.d.skip.length - 1], "off"]) }
                Btn { icon: "create_new_folder"; word: "Leave out a folder"; onClicked: askSkip.open() } }
            SetRow { title: "Are they whole?"; note: Backup.doing === "check" ? "Reading a part of them again. This can take some minutes" : win.d.checked ? "Checked " + win.when(win.d.checked * 1000) + ", all good" : "Reads a part of them again. Worth it once a month"; Btn { opacity: Backup.here && !Backup.busy ? 1 : 0.5; icon: "fact_check"; word: Backup.doing === "check" ? "Checking" : "Check"; onClicked: if (Backup.here) Backup.go("check") } }
            SetRow { id: pass; property string key; title: "The password"; note: key || "Without it nobody can open the backups on another computer. Write it down on paper"
                Timer { id: hide; interval: 30000; onTriggered: pass.key = "" }
                Connections { target: Backup; function onFinished(what, m) { if (what === "key") { pass.key = m.key ?? ""; hide.restart(); } } }
                HoldButton { implicitHeight: 38; icon: pass.key ? "visibility_off" : "visibility"; word: pass.key ? "Hold to hide" : "Hold to show"; onHeld: { fill = 0; if (pass.key) pass.key = ""; else Backup.go("key"); } } }
            SetRow { title: "Done with this disk"; note: "Eject lets you pull it out. With another disk, the backups on this one stay, and you need their password to open them again"; Btn { visible: Backup.here && !Backup.busy; icon: "eject"; word: "Eject"; onClicked: Backup.eject() } HoldButton { visible: !Backup.busy; implicitHeight: 38; icon: "link_off"; word: "Hold to use another"; onHeld: { fill = 0; win.page = 0; Backup.go("leave"); } } }
            }
        }
    }

    FolderDialog { id: askSkip; title: "A folder to leave out"; onAccepted: Backup.go("skip", [decodeURIComponent(String(selectedFolder)).replace("file://", ""), "on"]) }
    Component {
        id: browse
        Item {
            id: br
            property string snap: win.d.items[0]?.id ?? ""
            readonly property var it: win.d.items.find(i => i.id === snap) ?? null
            property string dir: it?.home ?? ""
            property var files: []
            property string got: ""
            function open(p) { dir = p; load(); }
            property bool found: false            // the list shows what a search brought
            function seek(t) { if (Backup.busy) return; if (t.trim().length < 2) { if (found) load(); return; } Backup.go("find", [snap, t.trim()]); }
            function load() { found = false; if (snap && dir) Backup.go("files", [snap, dir]); }
            Component.onCompleted: load()
            onSnapChanged: { got = ""; files = []; load(); }
            Connections { target: Backup; function onFinished(what, m) { if (what === "files") br.files = m.items ?? []; if (what === "find") { br.files = m.items ?? []; br.found = true; } if (what === "restore") br.got = m.to ?? ""; } }
            ListView {
                id: days
                width: parent.width; height: 34; orientation: ListView.Horizontal; spacing: 8; clip: true
                model: win.d.items
                delegate: Rectangle {
                    id: day
                    required property var modelData
                    readonly property bool on: br.snap === modelData.id
                    width: word.implicitWidth + 26; height: 32; radius: 16; color: on ? Theme.accent : Theme.card
                    Label { id: word; anchors.centerIn: parent; text: win.when(day.modelData.time); bold: day.on; font.pixelSize: Theme.px(12); color: day.on ? Theme.accentText : Theme.variant }
                    StateLayer { enabled: !Backup.busy; onClicked: br.snap = day.modelData.id }
                }
            }
            Row {
                id: trail
                visible: br.it !== null; y: 46; height: 36; spacing: 8
                IconButton { implicitWidth: 36; implicitHeight: 36; icon: "arrow_upward"; size: 19; enabled: !Backup.busy && br.dir !== br.it?.home; opacity: enabled ? 1 : 0.4; onClicked: br.open(br.dir.slice(0, br.dir.lastIndexOf("/"))) }
                Label { height: 36; width: br.width - 60 - 236 - whole.width; elide: Text.ElideLeft; verticalAlignment: Text.AlignVCenter; text: br.found ? (br.files.length ? `${br.files.length} found in this backup` : "Nothing with that name in this backup") : "Home" + br.dir.slice((br.it?.home ?? "").length).replace(/\//g, "  /  "); color: Theme.variant }
                Btn { id: whole; visible: !br.found && !Backup.busy; implicitHeight: 36; radius: 18; icon: "drive_folder_upload"; word: br.dir === br.it?.home ? "Get everything back" : "This whole folder"; onClicked: Backup.go("restore", [br.snap, br.dir]) }
                Field { width: 220; implicitHeight: 36; radius: 18; color: Theme.card; hint: "Search, then Enter"; onAccepted: t => br.seek(t) }
            }
            ListView {
                id: list
                anchors { top: trail.bottom; topMargin: 8; bottom: done.top; bottomMargin: 8; left: parent.left; right: parent.right }
                clip: true; model: br.files; boundsBehavior: Flickable.StopAtBounds; opacity: Backup.doing === "files" ? 0.4 : 1
                Behavior on opacity { Anim { type: Anim.Effects } }
                delegate: Rectangle {
                    id: file
                    required property var modelData
                    required property int index
                    width: list.width; height: 44; radius: 16; color: over.containsMouse ? Theme.card : "transparent"
                    Icon { x: 14; anchors.verticalCenter: parent.verticalCenter; text: file.modelData.dir ? "folder" : "draft"; filled: file.modelData.dir; size: 20; color: file.modelData.dir ? Theme.accent : Theme.variant }
                    Label { x: 48; width: parent.width - 320; elide: Text.ElideMiddle; anchors.verticalCenter: parent.verticalCenter; text: br.found ? "~" + file.modelData.path.slice((br.it?.home ?? "").length) : file.modelData.name; font.pixelSize: Theme.px(14) }
                    Label { anchors { right: parent.right; rightMargin: 136; verticalCenter: parent.verticalCenter } text: file.modelData.dir ? "" : Backup.size(file.modelData.size); color: Theme.dim; font.pixelSize: Theme.px(12) }
                    MouseArea { id: over; readonly property bool navStop: file.modelData.dir; readonly property int navRadius: 16; function press() { clicked(null); } anchors.fill: parent; hoverEnabled: true; cursorShape: file.modelData.dir ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: if (file.modelData.dir && !Backup.busy) br.open(file.modelData.path) }
                    Btn { anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter } implicitHeight: 32; icon: "settings_backup_restore"; word: "Get back"; opacity: Backup.busy ? 0.4 : 1; onClicked: Backup.go("restore", [br.snap, file.modelData.path]) }
                }
            }
            Rectangle {
                id: done
                anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
                height: br.got ? 56 : 0; visible: height > 1; radius: 20; color: Theme.selected; clip: true
                Behavior on height { Anim {} }
                Label { x: 20; width: parent.width - 180; elide: Text.ElideMiddle; anchors.verticalCenter: parent.verticalCenter; color: Theme.selectedText; text: "Copied to ~" + br.got.slice(Quickshell.env("HOME").length) }
                Btn { anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } main: true; icon: "folder_open"; word: "Show"; onClicked: Quickshell.execDetached(["xdg-open", br.got.slice(0, br.got.lastIndexOf("/"))]) }
            }
            Column {
                anchors.centerIn: parent; spacing: 20; visible: !Backup.here || win.d.items.length === 0
                Rara { anchors.horizontalCenter: parent.horizontalCenter; size: 96; mood: "sleep" }
                Label { anchors.horizontalCenter: parent.horizontalCenter; color: Theme.dim; text: Backup.here ? "No backups yet" : `Connect ${win.d.name} to look inside` }
            }
        }
    }
}
