import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services
import qs.modules.apps
import qs.modules.disks
import qs.modules.settings

// Ararya Updates: new versions, snapshots to go back to, and Arch news
AppWindow {
    id: win
    title: "Ararya Updates"
    page: Shell.updatesPage
    onPageChanged: Shell.updatesPage = page
    onQuit: Shell.updates = false
    Component.onCompleted: { Restore.refresh(); if (Date.now() / 1000 - Updates.data.checked > 600) Updates.check(); }
    pages: [
        { name: "Updates", icon: "deployed_code_update", badge: Updates.count, body: updates },
        { name: "Restore", icon: "history", body: restore, title: "Ararya Restore" },
        { name: "News", icon: "newspaper", badge: Updates.fresh.length, body: news, title: Updates.arch ? "Arch news" : "News" },
        { name: "This shell", icon: "auto_awesome", badge: Updates.next ? 1 : 0, body: own, title: "Ararya Shell" },
        { name: "Sources", icon: "hub", body: from, title: "Where updates come from" }
    ]
    mood: Updates.busy || Restore.busy ? "work" : Restore.error || Updates.data.error ? "worry" : page === 1 && Restore.data.pending ? "happy" : page === 0 && Updates.data.checked && !Updates.count ? "sleep" : "idle"
    says: page === 4 ? (Updates.arch ? "Arch, the AUR" : Updates.distro) + ", Flatpak and what you build yourself. I look at all of them."
        : page === 1 ? (Restore.data.why ? "I can not save this one. It needs a different kind of disk." : Restore.data.pending ? "Continue? Press restart and we are back at that save point." : Restore.busy ? "Hold on, saving the game" : Restore.data.on ? "I save the game before every update. If one goes wrong, we continue from there." : "Want me to save the game before every update?")
        : page === 3 ? (Updates.next ? "A new version of the arcade! I will keep your settings, and what you changed yourself." : "This is the newest arcade there is.")
        : page === 2 ? (Updates.fresh.length ? "Something on the notice board is new since your last update." : "Nothing new on the notice board.")
        : Updates.busy ? "Checking the machines" : Updates.data.restart ? "New parts are in. A restart switches them on." : Updates.count ? `${Updates.count} ${Updates.count === 1 ? "machine wants" : "machines want"} new parts.` : "Every machine is up to date. Quiet night."
    function day(t) { return Qt.formatDateTime(new Date(t * 1000), "d MMM yyyy, HH:mm"); }

    component Banner: Rectangle {
        id: ban
        property string icon
        property string words
        property color tone: Theme.accent
        default property alias extra: side.data
        width: parent.width; height: visible ? Math.max(56, text.implicitHeight + 28) : 0; radius: 20
        color: Qt.alpha(tone, 0.13)
        Icon { x: 18; anchors.verticalCenter: parent.verticalCenter; text: ban.icon; size: 22; color: ban.tone }
        Label { id: text; anchors { left: parent.left; leftMargin: 54; right: side.left; rightMargin: 14; verticalCenter: parent.verticalCenter } wrapMode: Text.WordWrap; text: ban.words }
        Row { id: side; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } spacing: 8 }
    }

    Component {
        id: updates
        Item {
            id: up
            property string of: ""
            readonly property string at: Updates.here.some(k => k.id === of) ? of : ""
            readonly property var seen: Updates.data.updates.filter(u => !at || u.from === at)
            readonly property var able: Updates.here.filter(k => (at ? k.id === at : k.id !== "firmware") && (k.id !== "aur" || Updates.data.helper))
            Column {
                id: top
                width: parent.width; spacing: 10
                Rectangle {
                    width: parent.width; height: 92; radius: 26; color: Theme.card
                    Column {
                        x: 24; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                        Label { text: Updates.data.error || (Updates.count ? `${Updates.count} ${Updates.count === 1 ? "update" : "updates"}` : Updates.data.checked ? "Up to date" : "Looking for updates"); bold: true; font.pixelSize: Theme.px(22) }
                        Label { color: Theme.dim; font.pixelSize: Theme.px(12); text: [Updates.count && Updates.data.download ? Updates.size(Updates.data.download) + " to download" : "", Updates.data.last ? "Last update " + win.day(Updates.data.last) : ""].filter(x => x).join("  \u00b7  ") }
                    }
                    Row {
                        anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter } spacing: 8
                        IconButton { id: again; anchors.verticalCenter: parent.verticalCenter; implicitWidth: 42; implicitHeight: 42; color: Theme.surface; icon: "refresh"; size: 20; enabled: !Updates.busy; onClicked: Updates.check()
                            RotationAnimation on rotation { running: Updates.busy; from: 0; to: 360; duration: 900; loops: Animation.Infinite; onRunningChanged: if (!running) Qt.callLater(() => again.rotation = 0) } }
                        Btn { visible: Updates.count > 0; implicitHeight: 42; radius: 21; main: true; icon: "download"; word: up.at ? "Update these" : Updates.here.length > 1 ? "Update all" : "Update"; enabled: up.able.length > 0 && !Jobs.has("updates"); opacity: enabled ? 1 : 0.45; onClicked: Updates.install(up.able.map(k => k.id)) }
                    }
                }
                Banner { visible: Updates.next !== ""; icon: "auto_awesome"; words: `Ararya Shell ${Updates.next} is out`; Btn { word: "Look"; onClicked: win.page = 3 } }
                Repeater {
                    model: ScriptModel { values: Updates.data.old ?? []; objectProp: "id" }
                    Banner { required property var modelData; icon: "restart_alt"; words: Updates.stuck || `${modelData.name} is updated, but still open in its old version` + (modelData.quits ? "" : ". Close it and open it again")
                        Btn { visible: modelData.quits; word: Updates.leaving ? "Closing" : "Open again"; enabled: !Updates.leaving; onClicked: Updates.reopen(modelData.id) } }
                }
                Banner { visible: Updates.data.restart; icon: "restart_alt"; words: "A new kernel is installed. Until you restart, a new USB drive or device may not work"; HoldButton { implicitHeight: 36; icon: "restart_alt"; word: "Hold to restart"; onHeld: { fill = 0; Quickshell.execDetached(["systemctl", "reboot"]); } } }
                Banner { visible: Updates.count > 0 && Updates.tight; tone: Theme.critical; icon: "hard_drive"; words: `Only ${Updates.size(Updates.data.free)} is free, which may be too little for this`; Btn { word: "Make room"; onClicked: { Shell.diskClean = true; Shell.disks = true; } } }
                Banner { visible: Updates.count > 0 && Sys.hasBattery && !Sys.plugged && Sys.battery < 40; tone: Theme.critical; icon: "battery_alert"; words: `The battery is at ${Sys.battery}%. Plug in the charger first, an update should not be cut short` }
                Banner { visible: Updates.count > 0 && Updates.days > 45 && !Updates.tight; icon: "event"; words: `The last update was ${Updates.days} days ago. This one is large. Give it some time, and leave the computer on` }
                Banner { visible: Updates.count > 0 && Updates.fresh.length > 0; tone: Theme.critical; icon: "priority_high"; words: "Read the news first: " + (Updates.fresh[0]?.title ?? ""); Btn { word: "Read"; onClicked: win.page = 2 } }
                Banner { visible: Updates.count > 0 && !Restore.data.on && !Restore.data.why; icon: "history"; words: "Turn on snapshots, so you can go back if an update breaks something"; Btn { word: "Turn on"; onClicked: { win.page = 1; Restore.run("on"); } } }
                Banner { visible: Updates.here.some(k => k.id === "aur") && !Updates.data.helper; icon: "info"; words: "Packages from the AUR need yay or paru. Without one they are only shown here" }
                Banner { visible: Object.keys(Updates.data.trouble).length > 0; tone: Theme.critical; icon: "cloud_off"; words: Object.values(Updates.data.trouble).join(". ") }
                Banner { visible: (Updates.data.waiting?.length ?? 0) > 0 && !Updates.count; icon: "description"; words: !Updates.data.waiting ? "" : `Updates brought ${Updates.data.waiting.length === 1 ? "a new settings file" : Updates.data.waiting.length + " new settings files"} for the system. Yours were kept, so nothing has to be done: ` + Updates.data.waiting.slice(0, 4).join(", ") }
                Banner { visible: up.at === "firmware"; icon: "restart_alt"; words: "Firmware is the software inside your hardware. It is put in while the computer restarts, so keep the charger connected" }
                Chips { visible: Updates.here.length > 1; width: parent.width; value: up.at; onPicked: v => up.of = v; options: [{ name: "Everything  " + Updates.count, value: "" }, ...Updates.here.map(k => ({ name: k.name + "  " + Updates.data.updates.filter(u => u.from === k.id).length, value: k.id }))] }
            }
            ListView {
                id: list
                anchors { top: top.bottom; topMargin: 14; bottom: parent.bottom; left: parent.left; right: parent.right }
                clip: true; spacing: 2; boundsBehavior: Flickable.StopAtBounds
                model: up.seen
                delegate: Item {
                    id: row
                    required property var modelData
                    required property int index
                    width: list.width; height: row.modelData.what ? 54 : 46
                    Enter { of: row; order: row.index; dy: 24; zoom: 0.98 }
                    Icon { x: 18; anchors.verticalCenter: parent.verticalCenter; size: 18; color: Theme.variant; text: ({ aur: "group", flatpak: "package_2", own: "storefront", git: "account_tree", firmware: "developer_board" })[row.modelData.from] ?? (/^linux(-|$)/.test(row.modelData.name) ? "memory" : /hypr|quickshell|qt6/.test(row.modelData.name) ? "desktop_windows" : "deployed_code") }
                    Column {
                        x: 52; width: parent.width * 0.42 - 52; anchors.verticalCenter: parent.verticalCenter; spacing: 1
                        Label { width: parent.width; elide: Text.ElideRight; text: row.modelData.name; font.pixelSize: Theme.px(14) }
                        Label { visible: text !== ""; width: parent.width; elide: Text.ElideRight; text: row.modelData.what ?? ""; color: Theme.dim; font.pixelSize: Theme.px(11) }
                    }
                    Row {
                        x: parent.width * 0.42 + 16; width: parent.width * 0.58 - 156; anchors.verticalCenter: parent.verticalCenter; spacing: 7
                        Label { text: row.modelData.old; color: Theme.dim; font.pixelSize: Theme.px(12) }
                        Icon { anchors.verticalCenter: parent.verticalCenter; text: "arrow_forward"; size: 13; color: Theme.dim }
                        Label { width: Math.min(implicitWidth, Math.max(60, parent.width - x)); elide: Text.ElideRight; text: row.modelData.note && row.modelData.from === "git" ? row.modelData.note : row.modelData.new; color: Theme.accent; font.pixelSize: Theme.px(12) }
                    }
                    Label { anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter } text: [row.modelData.from === "arch" ? "" : Updates.kinds.find(k => k.id === row.modelData.from)?.name, row.modelData.size ? Updates.size(row.modelData.size) : ""].filter(x => x).join("  \u00b7  "); color: Theme.dim; font.pixelSize: Theme.px(12) }
                }
            }
            Rara { anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: parent.verticalCenter; verticalCenterOffset: 60 } visible: Updates.count === 0 && !Updates.data.error; size: 110; mood: Updates.busy ? "work" : "sleep" }
        }
    }

    Component { id: from; Sources {} }
    Component {
        id: restore
        Item {
            id: rs
            property string chosen: ""
            readonly property var pick: Restore.data.items.find(i => i.id === chosen) ?? null
            Column {
                id: rtop
                width: parent.width; spacing: 10
                Banner { visible: Restore.data.why !== ""; tone: Theme.critical; icon: "block"; words: Restore.data.why }
                Banner { visible: Restore.error !== ""; tone: Theme.critical; icon: "error"; words: Restore.error }
                Banner { visible: Restore.data.pending; icon: "restart_alt"; words: "Ready. The next start uses the snapshot you chose"; HoldButton { implicitHeight: 36; icon: "restart_alt"; word: "Hold to restart"; onHeld: { fill = 0; Quickshell.execDetached(["systemctl", "reboot"]); } } }
                Banner { visible: Restore.data.went > 0 && !Restore.data.pending && Date.now() / 1000 - Restore.data.went < 86400; icon: "check_circle"; words: "Welcome back. The system is as it was on " + win.day(Restore.data.to) }
                Banner { visible: Restore.data.old ?? false; icon: "upgrade"; words: "A newer version of the part that takes snapshots is here"; Btn { word: "Put it in"; onClicked: Restore.run("on") } }
                Rectangle {
                    visible: Restore.data.why === ""
                    width: parent.width; height: 74; radius: 24; color: Theme.card
                    Column {
                        x: 22; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                        Label { text: "Snapshot before every update"; font.pixelSize: Theme.px(14) }
                        Label { text: "The last eight are kept. They take room as the system changes. Files in your home folder are never touched"; color: Theme.dim; font.pixelSize: Theme.px(12) }
                    }
                    Row {
                        anchors { right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter } spacing: 14
                        Btn { anchors.verticalCenter: parent.verticalCenter; icon: "add_a_photo"; word: "Take one now"; opacity: Restore.busy ? 0.5 : 1; onClicked: Restore.run("make") }
                        Toggle { anchors.verticalCenter: parent.verticalCenter; enabled: !Restore.busy; on: Restore.data.on; onToggled: Restore.run(Restore.data.on ? "off" : "on") }
                    }
                }
            }
            ListView {
                id: saves
                anchors { top: rtop.bottom; topMargin: 14; bottom: parent.bottom; left: parent.left; right: parent.right }
                clip: true; spacing: 6; boundsBehavior: Flickable.StopAtBounds
                model: ScriptModel { values: Restore.data.items; objectProp: "id" }
                displaced: Transition { Anim { property: "y" } }
                delegate: Rectangle {
                    id: save
                    required property var modelData
                    required property int index
                    readonly property bool on: rs.chosen === modelData.id
                    width: saves.width; height: on ? 128 : 60; radius: 20; clip: true
                    color: on ? Theme.card : "transparent"
                    Behavior on height { Anim {} }
                    Behavior on color { CAnim {} }
                    Enter { of: save; order: save.index; dy: 28; zoom: 0.97 }
                    Rectangle { x: 12; y: 11; width: 38; height: 38; radius: 13; color: Theme.surface; Icon { anchors.centerIn: parent; size: 19; color: save.on ? Theme.accent : Theme.variant; text: ({ auto: "deployed_code_update", before: "undo", manual: "photo_camera" })[save.modelData.kind] ?? "history" } }
                    Column {
                        x: 64; y: 11; spacing: 2
                        Label { text: save.modelData.note; font.pixelSize: Theme.px(14) }
                        Label { text: win.day(save.modelData.time) + "  \u00b7  Linux " + save.modelData.kernel; color: Theme.dim; font.pixelSize: Theme.px(12) }
                    }
                    StateLayer { height: 60; anchors.fill: undefined; width: parent.width; onClicked: rs.chosen = save.on ? "" : save.modelData.id }
                    Row {
                        x: 64; y: 70; spacing: 8
                        HoldButton { icon: "history"; word: "Hold to go back to this"; visible: !Restore.busy && !Restore.data.pending; onHeld: { fill = 0; Restore.run("restore", save.modelData.id); } }
                        HoldButton { visible: !Restore.busy; icon: "delete"; word: "Hold to delete"; onHeld: { fill = 0; Restore.run("delete", save.modelData.id); rs.chosen = ""; } }
                        Label { visible: Restore.busy; height: 46; verticalAlignment: Text.AlignVCenter; text: "Working on it"; color: Theme.dim }
                    }
                }
            }
            Column {
                anchors { centerIn: parent; verticalCenterOffset: 40 } spacing: 22
                visible: Restore.data.items.length === 0 && Restore.data.why === ""
                Rara { anchors.horizontalCenter: parent.horizontalCenter; size: 96; mood: Restore.busy ? "work" : "idle" }
                Label { anchors.horizontalCenter: parent.horizontalCenter; text: "No save points yet"; color: Theme.dim }
            }
        }
    }

    Component {
        id: own
        Item {
            Rectangle {
                id: hero
                width: parent.width; height: 92; radius: 26; color: Theme.card
                Logo { x: 26; anchors.verticalCenter: parent.verticalCenter; size: 34 }
                Column {
                    x: 82; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                    Label { text: Updates.next ? `Version ${Updates.next} is out` : "Version " + Updates.version; bold: true; font.pixelSize: Theme.px(22) }
                    Label { color: Theme.dim; font.pixelSize: Theme.px(12); text: Updates.next ? "You have " + Updates.version : Updates.data.shellError || (Updates.data.checked ? "This is the newest one" : "Looking for a newer one") }
                }
                Row {
                    anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter } spacing: 8
                    Btn { implicitHeight: 42; radius: 21; icon: "open_in_new"; word: "GitHub"; onClicked: Qt.openUrlExternally("https://github.com/Araryarch67/Ararya-Shell/releases") }
                    Btn { visible: Updates.next !== ""; implicitHeight: 42; radius: 21; main: true; icon: "download"; word: "Update"; enabled: !Jobs.has("updates"); opacity: enabled ? 1 : 0.45; onClicked: Updates.installShell() }
                }
            }
            ListView {
                id: notes
                anchors { top: hero.bottom; topMargin: 14; bottom: parent.bottom; left: parent.left; right: parent.right }
                clip: true; spacing: 10; boundsBehavior: Flickable.StopAtBounds
                model: Updates.data.releases
                delegate: Rectangle {
                    id: rel
                    required property var modelData
                    required property int index
                    width: notes.width; height: told.implicitHeight + 36; radius: 22; color: Theme.card
                    Enter { of: rel; order: rel.index; dy: 34 }
                    Column {
                        id: told
                        x: 22; y: 18; width: parent.width - 44; spacing: 8
                        Row {
                            spacing: 10
                            Label { text: rel.modelData.version; bold: true; font.pixelSize: Theme.px(16) }
                            Label { anchors.verticalCenter: parent.verticalCenter; text: Qt.formatDateTime(new Date(rel.modelData.time * 1000), "d MMMM yyyy") + (Updates.newer(rel.modelData.version, Updates.version) ? "  \u00b7  New" : rel.modelData.version === Updates.version ? "  \u00b7  You have this one" : ""); color: Updates.newer(rel.modelData.version, Updates.version) ? Theme.accent : Theme.dim; font.pixelSize: Theme.px(12) }
                        }
                        Label { width: parent.width; wrapMode: Text.WordWrap; textFormat: Text.MarkdownText; text: rel.modelData.notes.replace(/!\[[^\]]*\]\([^)]*\)/g, "").replace(/!\[/g, "[").replace(/<[^>]*>/g, ""); color: Theme.variant; linkColor: Theme.accent; lineHeight: 1.15; onLinkActivated: l => { if (/^https:/.test(l)) Qt.openUrlExternally(l); } }
                    }
                }
            }
        }
    }

    Component {
        id: news
        ListView {
            id: board
            clip: true; spacing: 10; boundsBehavior: Flickable.StopAtBounds
            model: Updates.data.news
            delegate: Rectangle {
                id: paper
                required property var modelData
                required property int index
                width: board.width; height: words.implicitHeight + 36; radius: 22; color: Theme.card
                Enter { of: paper; order: paper.index; dy: 34 }
                Column {
                    id: words
                    x: 22; y: 18; width: parent.width - 44; spacing: 6
                    Label { width: parent.width; wrapMode: Text.WordWrap; text: paper.modelData.title; bold: true; font.pixelSize: Theme.px(15) }
                    Label { text: Qt.formatDateTime(new Date(paper.modelData.time * 1000), "d MMMM yyyy") + (paper.modelData.fresh ? "  \u00b7  New since your last update" : ""); color: paper.modelData.fresh ? Theme.accent : Theme.dim; font.pixelSize: Theme.px(12) }
                    Label { width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight; text: paper.modelData.text; color: Theme.variant; lineHeight: 1.15 }
                }
                StateLayer { onClicked: Qt.openUrlExternally(paper.modelData.link) }
            }
        }
    }
}
