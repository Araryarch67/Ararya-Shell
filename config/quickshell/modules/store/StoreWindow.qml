import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.config
import qs.components
import qs.services
import qs.modules.apps
import qs.modules.disks
import qs.modules.settings

// Ararya Store: apps from Arch, Flathub and the AUR in one place (scripts/store.py). Installing goes through Jobs.
AppWindow {
    id: win
    title: "Ararya Store"
    wide: 1120; tall: 760
    onQuit: Shell.store = false
    readonly property string script: Quickshell.shellPath("scripts/store.py")
    property var home: null              // popular, rising, new
    property string kind: ""             // the shelf that is open
    property var shelf: []
    property int leaf: 1                 // how many pages of it
    property bool full: true             // there is more
    property var mine: null              // what is installed
    property var found: null             // { apps, hint, trouble, more }
    property string q: ""
    property string open: ""             // key of the app on the page
    property var card: null              // what was known before it was looked up
    property var app: null
    property int at: 0                   // which source
    property var goes: null              // what would leave with it
    property string trouble: ""
    readonly property var src: app?.sources[at] ?? null
    readonly property var kinds: [{ name: "Popular", value: "" }, { name: "Games", value: "game" }, { name: "Internet", value: "network" }, { name: "Music and video", value: "audiovideo" }, { name: "Pictures", value: "graphics" }, { name: "Office", value: "office" }, { name: "Development", value: "development" }, { name: "Learning", value: "education" }, { name: "Science", value: "science" }, { name: "Health", value: "healthfitness" }, { name: "Tools", value: "utility" }, { name: "System", value: "system" }]
    readonly property var from: ({ arch: Updates.distro, aur: "AUR", flatpak: "Flatpak", own: "GitHub" })
    readonly property int menu: DesktopEntries.applications.values.length      // the menu is read when somebody asks, so ask early
    readonly property bool working: Jobs.has("store")
    pages: [{ name: "Discover", icon: "storefront", body: discover }, { name: "Installed", icon: "inventory_2", body: installed }]
    mood: working ? "work" : trouble ? "worry" : q !== "" && found && !found.more && !found.apps.length ? "worry" : "idle"
    says: trouble || (working ? "Unpacking a new cabinet. You can close this window, it goes on." : open !== "" ? (!src ? "Taking it off the shelf" : src.from === "own" ? "The same person who built me built this one. It comes straight from its page on GitHub." : src?.from === "aur" ? "Volunteers made this one, and nobody checks it. You see what it does before it is built." : src?.from === "flatpak" ? "This one lives in its own box. What it may touch is on this page." : "Arch builds this one, and it updates together with the system.")
        : q !== "" ? (!found || found.more ? "Looking on every shelf" : found.apps.length ? `${found.apps.length} ${found.apps.length === 1 ? "machine fits" : "machines fit"} those words.` : "Nobody has that one. Try other words, or what it is for.") : page === 1 ? "Everything you brought in. The big ones are easy to find by size." : "New machines for the arcade! Say what you need: a name, or what it is for.")

    // one question at a time; a newer one takes its place
    component Ask: Process {
        id: ask
        property var next: null
        signal said(var d)
        function go(...a) { next = a; if (running) signal(15); else turn(); }
        function drop() { next = null; if (running) { stale = true; signal(15); } }
        property bool stale: false
        function turn() { command = ["setpriv", "--pdeathsig", "TERM", "python3", "-I", win.script, ...next]; next = null; stale = false; running = true; }
        stdout: SplitParser { onRead: l => { if (ask.next || ask.stale) return; try { const d = JSON.parse(l); win.trouble = d.error ?? ""; ask.said(d); } catch (e) { console.warn("store:", e); } } }
        onExited: if (next) turn()
    }
    Ask { id: front; onSaid: d => { if (!d.error) win.home = d; } }
    Ask { id: rack; onSaid: d => { if (d.error) return; const had = win.leaf > 1 ? win.shelf : []; win.full = d.apps.length < 40; win.shelf = had.concat(d.apps.filter(a => !had.some(b => b.id === a.id))); } }
    Ask { id: here; onSaid: d => { if (!d.error) win.mine = d.apps; } }
    Ask { id: finder; onSaid: d => { if (!d.error) win.found = d; } }
    Ask { id: about; onSaid: d => { if (d.error) return; const was = win.src?.from ?? ""; win.app = d; const have = d.sources.findIndex(s => s.have), same = d.sources.findIndex(s => s.from === was); win.at = Math.max(0, was && same >= 0 ? same : have); } }
    Ask { id: leave; onSaid: d => { if (!d.error) win.goes = d; } }
    Component.onCompleted: { front.go("front"); here.go("mine"); Shell.storeFind ? ask(Shell.storeFind) : field.take(); Shell.storeFind = ""; }
    onKindChanged: { shelf = []; leaf = 1; full = true; trouble = ""; if (kind) rack.go("kind", kind); }
    onPageChanged: { back(); if (q) ask(""); }
    onQChanged: { found = null; if (q.length > 1) finder.go("search", q); else finder.drop(); }
    onAtChanged: goes = null
    Connections {
        target: Shell
        function onStoreFindChanged() { if (Shell.storeFind) { win.ask(Shell.storeFind); Shell.storeFind = ""; } }
    }
    Connections {
        target: Jobs
        function onEnded(j) { if (!["store", "packages", "updates"].includes(j.tag)) return; win.goes = null; here.go("mine"); front.go("front"); if (win.kind) { win.leaf = 1; rack.go("kind", win.kind); } if (win.open) about.go("app", ...win.open.split(" ")); if (win.q.length > 1) finder.go("search", win.q); }
    }
    Connections { target: Updates; function onReopened(id) { if (win.open === "own:" + id) about.go("app", win.open); } }
    function ask(t) { back(); field.text = t; pace.stop(); q = t.trim(); }
    function show(a) { card = a; app = null; at = 0; goes = null; trouble = ""; open = a.key; about.go("app", ...a.key.split(" ")); }
    function back() { open = ""; app = null; card = null; goes = null; trouble = ""; about.drop(); }
    function size(b) { return b >= 1e9 ? (b / 1e9).toFixed(1) + " GB" : b >= 1e6 ? Math.round(b / 1e6) + " MB" : Math.max(1, Math.round(b / 1e3)) + " KB"; }
    function many(n) { return n >= 1e6 ? (n / 1e6).toFixed(1) + " million" : n >= 1000 ? Math.round(n / 1000) + ",000" : String(n); }
    function install() {
        const name = app.name, s = src;
        if (s.from === "arch") Jobs.install(name, [s.id], "store");
        else if (s.from === "aur") Jobs.aur(name, app.helper, s.id, "store");
        else Jobs.run(name, ["python3", "-I", script, "get", s.from, s.id], { tag: "store", only: ["pacman"] });
    }
    function remove(all) { Jobs.run("Remove " + app.name, ["python3", "-I", script, "drop", src.pack || !["flatpak", "own"].includes(src.from) ? "pacman" : src.from, src.pack || src.id, ...(all && src.from === "flatpak" ? ["all"] : [])], { tag: "store", only: ["pacman"] }); }
    function start(id) { if (!DefaultApps.start(id)) trouble = "It has no entry in the menu yet. Try again in a moment."; }

    Timer { id: pace; interval: 450; onTriggered: { if (win.open) win.back(); win.q = field.text.trim(); } }
    heading: [
        Btn { visible: win.open !== ""; implicitHeight: 38; radius: 19; icon: "arrow_back"; word: "Back"; onClicked: win.back() },
        Field {
            id: field
            width: 300; implicitHeight: 38; radius: 19; color: Theme.card
            hint: "Search apps, or what they are for"
            onTextChanged: if (text.trim() !== win.q) pace.restart()
            onSent: { pace.stop(); pace.triggered(); }
            IconButton { visible: field.text !== ""; anchors { right: parent.right; rightMargin: 5; verticalCenter: parent.verticalCenter } implicitWidth: 28; implicitHeight: 28; icon: "close"; size: 15; tone: Theme.variant; onClicked: { win.ask(""); field.take(); } }
        }
    ]

    // ---- small parts
    component Pic: Item {
        id: pic
        property string url
        property string look
        property string of
        readonly property string file: look === "" ? "" : look.startsWith("/") ? "file://" + look : Quickshell.iconPath(look, true)
        Image { id: img; anchors.fill: parent; asynchronous: true; source: pic.file || pic.url; sourceSize: Qt.size(width * 2, height * 2); fillMode: Image.PreserveAspectFit; opacity: status === Image.Ready ? 1 : 0; Behavior on opacity { Anim { type: Anim.Effects } } }
        Rectangle { anchors.fill: parent; visible: img.status !== Image.Ready; radius: width * 0.3; color: Theme.surface; Icon { anchors.centerIn: parent; text: pic.of === "aur" ? "group" : "deployed_code"; size: parent.width * 0.5; color: Theme.variant } }
    }
    component Tile: Rectangle {
        id: tile
        required property var modelData
        required property int index
        readonly property string first: modelData.arch ? "arch" : modelData.flat ? "flatpak" : modelData.own ? "own" : "aur"
        width: parent?.cell ?? 0; height: 82; radius: 22; color: Theme.card
        Enter { of: tile; order: tile.index % 12; dy: 24; zoom: 0.97 }
        Pic { x: 14; width: 46; height: 46; anchors.verticalCenter: parent.verticalCenter; url: tile.modelData.icon; of: tile.first }
        Column {
            x: 72; width: parent.width - 86; anchors.verticalCenter: parent.verticalCenter; spacing: 2
            Item {
                width: parent.width; height: nm.implicitHeight
                Label { id: nm; width: Math.min(implicitWidth, parent.width - (sign.visible ? 22 : 0)); elide: Text.ElideRight; bold: true; font.pixelSize: Theme.px(14); text: tile.modelData.name }
                Icon { id: sign; visible: !!tile.modelData.here; x: nm.width + 6; anchors.verticalCenter: parent.verticalCenter; text: "check_circle"; filled: true; size: 15; color: Theme.accent }
            }
            Label { width: parent.width; elide: Text.ElideRight; maximumLineCount: 1; color: Theme.variant; font.pixelSize: Theme.px(12); text: tile.modelData.note }
            Label { width: parent.width; elide: Text.ElideRight; color: Theme.dim; font.pixelSize: Theme.px(11); text: tile.modelData.own ? "From the maker of Ararya Shell" : [["arch", Updates.distro], ["flat", "Flatpak"], ["aur", "AUR"]].filter(x => tile.modelData[x[0]]).map(x => x[1]).join(", ") }
        }
        StateLayer { onClicked: win.show(tile.modelData) }
    }
    component Shelf: Column {
        id: rows
        property string name
        property var apps: []
        visible: apps.length > 0
        width: parent.width; spacing: 10
        Label { visible: rows.name !== ""; text: rows.name; bold: true; font.pixelSize: Theme.px(16) }
        Grid {
            readonly property real cell: (width - 20) / 3
            width: parent.width; columns: 3; spacing: 10
            Repeater { model: ScriptModel { values: rows.apps; objectProp: "id" } Tile {} }
        }
    }
    component Note: Rectangle {
        id: hintbox
        property string icon: "info"
        property string words
        property color tone: Theme.accent
        default property alias extra: side.data
        width: parent.width; height: visible ? Math.max(52, said.implicitHeight + 26) : 0; radius: 20; color: Qt.alpha(tone, 0.13)
        Icon { x: 18; anchors.verticalCenter: parent.verticalCenter; text: hintbox.icon; size: 21; color: hintbox.tone }
        Label { id: said; anchors { left: parent.left; leftMargin: 52; right: side.left; rightMargin: 14; verticalCenter: parent.verticalCenter } wrapMode: Text.WordWrap; text: hintbox.words }
        Row { id: side; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } spacing: 8 }
    }
    component Waiting: Rara { anchors.centerIn: parent; size: 100; mood: "work" }

    // ---- discover, and what was found
    Component {
        id: discover
        Item {
            Flickable {
                id: roll
                anchors.fill: parent; clip: true; contentHeight: all.height + 10; boundsBehavior: Flickable.StopAtBounds
                visible: win.open === ""
                Column {
                    id: all
                    width: parent.width; spacing: 18
                    Note { visible: win.trouble !== ""; tone: Theme.critical; icon: "cloud_off"; words: win.trouble; Btn { word: "Try again"; onClicked: win.kind ? rack.go("kind", win.kind) : front.go("front") } }
                    Note { visible: (win.home?.age ?? 0) > 13; icon: "deployed_code_update"; words: `The list of packages is ${win.home?.age} days old. Update first, or some apps may not be found`; Btn { word: "Updates"; onClicked: { Shell.updatesPage = 0; Shell.updates = true; } } }
                    Column {
                        visible: win.q !== ""; width: parent.width; spacing: 14
                        Note { visible: !!win.found?.hint; icon: "swap_horiz"; words: win.found?.hint ?? "" }
                        Note { visible: (win.found?.trouble.length ?? 0) > 0; tone: Theme.critical; icon: "cloud_off"; words: (win.found?.trouble ?? []).join(" and ") + " did not answer, so something may be missing" }
                        Shelf { apps: win.found?.apps ?? [] }
                        Label { visible: !win.found || win.found.more; anchors.horizontalCenter: parent.horizontalCenter; text: win.found?.apps.length ? "Looking at Flathub and the AUR too" : "Looking"; color: Theme.dim }
                    }
                    Column {
                        visible: win.q === ""; width: parent.width; spacing: 18
                        Chips { width: parent.width; value: win.kind; options: win.kinds; onPicked: v => { win.kind = v; roll.contentY = 0; } }
                        Shelf { visible: win.kind === "" && !!win.home; name: "Made by Ararya"; apps: win.home?.own ?? [] }
                        Shelf { visible: win.kind === "" && !!win.home; name: "Popular"; apps: win.home?.popular ?? [] }
                        Shelf { visible: win.kind === "" && !!win.home; name: "On the rise"; apps: win.home?.rising ?? [] }
                        Shelf { visible: win.kind === "" && !!win.home; name: "New"; apps: win.home?.new ?? [] }
                        Shelf { visible: win.kind !== ""; apps: win.shelf }
                        Btn { visible: win.kind !== "" && win.shelf.length > 0 && !win.full; anchors.horizontalCenter: parent.horizontalCenter; implicitHeight: 42; radius: 21; icon: rack.running ? "hourglass_top" : "expand_more"; word: "Show more"; onClicked: if (!rack.running) { win.leaf++; rack.go("kind", win.kind, String(win.leaf)); } }
                    }
                }
            }
            Waiting { visible: win.open === "" && !win.trouble && (win.q ? !win.found : win.kind ? !win.shelf.length : !win.home) }
            Page {}
        }
    }

    // ---- installed
    Component {
        id: installed
        Item {
            id: inn
            property string of: "apps"
            property string by: "name"
            readonly property var seen: {
                const w = win.q.toLowerCase(), l = (win.mine ?? []).filter(a => (of === "apps" ? a.window : of === "tools" ? !a.window : a.from === of) && (!w || (a.name + " " + a.id + " " + a.note).toLowerCase().includes(w)));
                return by === "size" ? [...l].sort((a, b) => b.size - a.size) : by === "time" ? [...l].sort((a, b) => b.time - a.time) : l;
            }
            Item {
                id: bar
                visible: win.open === ""; width: parent.width; height: 30
                Chips { width: parent.width - 260; value: inn.of; onPicked: v => inn.of = v; options: [{ name: "Apps", value: "apps" }, { name: "Without a window", value: "tools" }, { name: "Flatpak", value: "flatpak" }, { name: "AUR", value: "aur" }] }
                Chips { anchors.right: parent.right; value: inn.by; onPicked: v => inn.by = v; options: [{ name: "Name", value: "name" }, { name: "Size", value: "size" }, { name: "Newest", value: "time" }] }
            }
            ListView {
                id: list
                anchors { top: bar.bottom; topMargin: 14; bottom: parent.bottom; left: parent.left; right: parent.right }
                visible: win.open === ""; clip: true; spacing: 2; boundsBehavior: Flickable.StopAtBounds
                model: inn.seen
                delegate: Rectangle {
                    id: row
                    required property var modelData
                    required property int index
                    width: list.width; height: 58; radius: 18; color: "transparent"
                    Enter { of: row; order: row.index; dy: 24; zoom: 0.98 }
                    Pic { x: 12; width: 36; height: 36; anchors.verticalCenter: parent.verticalCenter; look: row.modelData.look; of: row.modelData.from }
                    Column {
                        x: 62; width: parent.width - 62 - 230; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                        Label { width: parent.width; elide: Text.ElideRight; text: row.modelData.name; font.pixelSize: Theme.px(14) }
                        Label { width: parent.width; elide: Text.ElideRight; visible: text !== ""; text: row.modelData.note; color: Theme.dim; font.pixelSize: Theme.px(12) }
                    }
                    Label { anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter } color: Theme.dim; font.pixelSize: Theme.px(12); text: [win.from[row.modelData.from], row.modelData.size ? win.size(row.modelData.size) : ""].filter(x => x).join("  \u00b7  ") }
                    StateLayer { onClicked: win.show(row.modelData) }
                }
            }
            Label { anchors.centerIn: parent; visible: win.open === "" && !!win.mine && !inn.seen.length; text: "Nothing here"; color: Theme.dim }
            Waiting { visible: win.open === "" && !win.mine }
            Page {}
        }
    }

    // ---- one app
    component Page: Flickable {
        id: page
        anchors.fill: parent; visible: win.open !== ""; clip: true; contentHeight: col.height + 10; boundsBehavior: Flickable.StopAtBounds
        readonly property var a: win.app
        readonly property var s: win.src
        onVisibleChanged: if (visible) { contentY = 0; come.go(); }
        Enter { id: come; of: col; when: false; dy: 30; zoom: 1 }
        Column {
            id: col
            width: parent.width; spacing: 16
            Rectangle {
                width: parent.width; height: Math.max(120, names.implicitHeight + 44); radius: 26; color: Theme.card
                Pic { x: 22; width: 76; height: 76; anchors.verticalCenter: parent.verticalCenter; url: page.a?.icon || win.card?.icon || ""; look: win.card?.look ?? ""; of: page.s?.from ?? "" }
                Column {
                    id: names
                    anchors { left: parent.left; leftMargin: 118; right: acts.left; rightMargin: 16; verticalCenter: parent.verticalCenter } spacing: 4
                    Label { width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; bold: true; font.pixelSize: Theme.px(22); text: page.a && (page.a.icon || !win.card?.name) ? page.a.name : win.card?.name ?? page.a?.name ?? "" }
                    Label { width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight; color: Theme.variant; text: page.a?.note || win.card?.note || "" }
                    Row {
                        spacing: 6; visible: by.text !== ""
                        Icon { visible: page.a?.sure ?? false; anchors.verticalCenter: parent.verticalCenter; text: "verified"; filled: true; size: 15; color: Theme.accent }
                        Label { id: by; color: Theme.dim; font.pixelSize: Theme.px(12); text: [(page.a?.by ?? "") + (page.a?.sure ? ", checked by Flathub" : ""), page.a && !page.a.free ? "Not open source" : "", win.card?.gets ? win.many(win.card.gets) + " downloads a month" : ""].filter(x => x).join("  \u00b7  ") }
                    }
                }
                Row {
                    id: acts
                    anchors { right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter } spacing: 8
                    visible: !!page.s
                    Btn { visible: !!page.s?.newer; implicitHeight: 44; radius: 22; main: true; icon: "download"; word: win.working ? "Working" : "Update"; enabled: !win.working; opacity: enabled ? 1 : 0.45; onClicked: win.install() }
                    Btn { visible: !!page.s?.have && page.s.open !== ""; implicitHeight: 44; radius: 22; main: !page.s?.newer; icon: "open_in_new"; word: "Open"; onClicked: win.start(page.s.open) }
                    Btn { visible: !!page.s?.have && !page.s.stays; implicitHeight: 44; radius: 22; icon: "delete"; word: "Remove"; enabled: !win.working; opacity: enabled ? 1 : 0.45; onClicked: { if (!page.s.pack && ["flatpak", "own"].includes(page.s.from)) { page.s.from === "flatpak" ? leave.go("goes", "flatpak:" + page.s.id) : (win.goes = { stays: "", goes: [], size: page.s.size }); } else leave.go("goes", page.s.pack || page.s.id); } }
                    Btn { visible: !!page.s && !page.s.have; implicitHeight: 44; radius: 22; main: true; icon: "download"; word: win.working ? "Working" : "Install"; enabled: !win.working && (page.s?.from !== "aur" || !!page.a?.helper); opacity: enabled ? 1 : 0.45; onClicked: win.install() }
                }
            }
            Note { visible: win.trouble !== ""; tone: Theme.critical; icon: "error"; words: win.trouble }
            Note { visible: page.s?.stale ?? false; icon: "restart_alt"; words: Updates.stuck || `${page.a?.name} is still open in its old version. ` + (page.s?.quits ? "Open it again to use the new one" : "Close it and open it again to use the new one")
                Btn { visible: page.s?.quits ?? false; word: Updates.leaving ? "Closing" : "Open again"; enabled: !Updates.leaving; onClicked: Updates.reopen(page.s.id) } }
            // before it goes
            Rectangle {
                visible: !!win.goes
                width: parent.width; height: visible ? going.implicitHeight + 36 : 0; radius: 24; color: Qt.tint(Theme.card, Qt.alpha(Theme.critical, 0.12))
                Column {
                    id: going
                    x: 22; y: 18; width: parent.width - 44; spacing: 12
                    Label { width: parent.width; wrapMode: Text.WordWrap; text: win.goes?.stays ? "It has to stay" : `Remove ${page.a?.name ?? ""}?`; bold: true; font.pixelSize: Theme.px(16) }
                    Label { width: parent.width; wrapMode: Text.WordWrap; color: Theme.variant; lineHeight: 1.15; text: win.goes?.stays ? win.goes.stays : [win.goes?.size ? `This gives back ${win.size(win.goes.size)}.` : "", win.goes?.goes.length ? "Nothing else needs these, so they go too: " + win.goes.goes.slice(0, 14).join(", ") + (win.goes.goes.length > 14 ? ` and ${win.goes.goes.length - 14} more.` : ".") : "", "Your files and its settings stay in your home folder."].filter(x => x).join(" ") }
                    Row {
                        spacing: 8
                        HoldButton { visible: !win.goes?.stays; icon: "delete"; word: "Hold to remove"; onHeld: { fill = 0; win.remove(); win.goes = null; } }
                        HoldButton { visible: (win.goes?.saved ?? 0) > 0; icon: "delete_forever"; word: `Hold to remove with its data, ${win.size(win.goes?.saved ?? 0)}`; onHeld: { fill = 0; win.remove(true); win.goes = null; } }
                        Btn { implicitHeight: 46; radius: 23; word: win.goes?.stays ? "All right" : "Keep it"; onClicked: win.goes = null }
                    }
                }
            }
            // where it comes from
            Row {
                id: ways
                visible: !!page.a; width: parent.width; spacing: 10
                readonly property int n: page.a?.sources.length ?? 1
                Repeater {
                    model: page.a?.sources ?? []
                    Rectangle {
                        id: way
                        required property var modelData
                        required property int index
                        readonly property bool on: win.at === index
                        width: (ways.width - 10 * (ways.n - 1)) / ways.n; height: 104; radius: 22; color: Theme.card
                        border { width: on && ways.n > 1 ? 2 : 0; color: Theme.accent }
                        Column {
                            x: 18; width: parent.width - 36; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                            Item {
                                width: parent.width; height: 20
                                Label { bold: true; anchors.verticalCenter: parent.verticalCenter; font.pixelSize: Theme.px(14); color: way.on && ways.n > 1 ? Theme.accent : Theme.text; text: ({ arch: "From " + Updates.distro, flatpak: "From Flathub", aur: "From the AUR", own: "From GitHub" })[way.modelData.from] }
                                Label { anchors { right: parent.right; verticalCenter: parent.verticalCenter } font.pixelSize: Theme.px(12); color: way.modelData.have ? Theme.accent : Theme.dim; text: way.modelData.have ? "Installed" : way.index === 0 && ways.n > 1 ? "Suggested" : "" }
                            }
                            Label { width: parent.width; elide: Text.ElideRight; color: Theme.variant; font.pixelSize: Theme.px(12); text: way.modelData.id + (way.modelData.version ? "  " + way.modelData.version : "") + (way.modelData.newer ? `, ${way.modelData.newer} is out` : "") }
                            Label { width: parent.width; elide: Text.ElideRight; color: Theme.dim; font.pixelSize: Theme.px(12)
                                text: way.modelData.from === "aur" ? `${way.modelData.votes ?? 0} votes` + (way.modelData.changed ? ", changed " + Qt.formatDateTime(new Date(way.modelData.changed * 1000), "d MMM yyyy") : "")
                                    : [way.modelData.download && (!way.modelData.have || way.modelData.newer) ? win.size(way.modelData.download) + " to download" : "", way.modelData.size ? win.size(way.modelData.size) + " on disk" : ""].filter(x => x).join(", ") }
                        }
                        StateLayer { onClicked: win.at = way.index }
                    }
                }
            }
            Note { visible: page.s?.from === "aur" && !page.s.have && !page.a.helper; icon: "info"; words: "Apps from the AUR need yay or paru, and neither is installed" }
            Note { visible: page.s?.old ?? false; tone: Theme.critical; icon: "warning"; words: page.s?.from === "aur" ? "Somebody marked this package as out of date" : "Its makers no longer look after this version" }
            Note { visible: page.s?.from === "flatpak" && page.s.runtimeHere === false && !page.s.have; icon: "package_2"; words: `The first app of its kind also brings ${page.s?.runtime || "a base"}` + (page.s?.runtimeSize ? `, ${win.size(page.s.runtimeSize)} on disk. Later apps share it` : "") }
            // pictures
            ListView {
                id: shots
                visible: count > 0; width: parent.width; height: 220; orientation: ListView.Horizontal; spacing: 10; clip: true; boundsBehavior: Flickable.StopAtBounds
                model: page.a?.shots ?? []
                delegate: Rectangle {
                    id: shot
                    required property var modelData
                    required property int index
                    width: Math.min(420, 220 * modelData.ratio); height: 220; radius: 18; color: Theme.card; clip: true
                    Image { anchors.fill: parent; asynchronous: true; source: shot.modelData.small; sourceSize.height: 440; fillMode: Image.PreserveAspectFit; opacity: status === Image.Ready ? 1 : 0; Behavior on opacity { Anim { type: Anim.Effects } } }
                    StateLayer { ripples: false; onClicked: { large.at = shot.index; large.on = true; } }
                }
            }
            Label { visible: text !== ""; width: parent.width; wrapMode: Text.WordWrap; lineHeight: 1.2; color: Theme.variant; font.pixelSize: Theme.px(14); text: page.a?.about || (page.a && page.s?.note !== page.a.note ? page.s?.note ?? "" : "") }
            Column {
                visible: !!page.s?.may; width: parent.width; spacing: 10
                Label { text: "What it may use"; bold: true; font.pixelSize: Theme.px(16) }
                Flow {
                    width: parent.width; spacing: 8
                    Repeater {
                        model: page.s?.may ?? []
                        Rectangle {
                            id: can
                            required property var modelData
                            width: cw.implicitWidth + 50; height: 36; radius: 18; color: modelData.wide ? Qt.alpha(Theme.critical, 0.16) : Theme.card
                            Icon { x: 14; anchors.verticalCenter: parent.verticalCenter; text: can.modelData.icon; size: 17; color: can.modelData.wide ? Theme.critical : Theme.variant }
                            Label { id: cw; x: 38; anchors.verticalCenter: parent.verticalCenter; text: can.modelData.text }
                        }
                    }
                }
            }
            Column {
                visible: !!page.a?.changes; width: parent.width; spacing: 8
                Label { text: "In the newest version"; bold: true; font.pixelSize: Theme.px(16) }
                Label { width: parent.width; wrapMode: Text.WordWrap; lineHeight: 1.2; color: Theme.variant; text: page.a?.changes ?? "" }
            }
            Row {
                visible: !!page.a; spacing: 14
                Btn { visible: !!page.a?.web; icon: "language"; word: "Web site"; onClicked: Qt.openUrlExternally(page.a.web) }
                Label { anchors.verticalCenter: parent.verticalCenter; color: Theme.dim; font.pixelSize: Theme.px(12); text: page.a?.license ? "License: " + page.a.license : "" }
            }
        }
        Rara { visible: !page.a && !win.trouble; x: (parent.width - width) / 2; y: 210; size: 80; mood: "work" }
    }

    // a picture, large
    Rectangle {
        id: large
        property bool on: false
        property int at: 0
        readonly property var pics: win.app?.shots ?? []
        parent: win.contentItem; anchors.fill: parent; z: 20
        visible: opacity > 0; opacity: on && pics.length ? 1 : 0; color: Qt.alpha(Theme.base, 0.94)
        Behavior on opacity { Anim { type: Anim.Effects } }
        MouseArea { anchors.fill: parent; hoverEnabled: true; onClicked: large.on = false; onWheel: w => large.turn(w.angleDelta.y < 0 ? 1 : -1) }
        function turn(n) { at = (at + n + pics.length) % Math.max(1, pics.length); }
        Image { anchors { fill: parent; margins: 60 } asynchronous: true; source: large.on ? large.pics[large.at]?.big ?? "" : ""; fillMode: Image.PreserveAspectFit }
        IconButton { visible: large.pics.length > 1; anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter } implicitWidth: 42; implicitHeight: 42; color: Theme.card; icon: "chevron_left"; size: 24; onClicked: large.turn(-1) }
        IconButton { visible: large.pics.length > 1; anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } implicitWidth: 42; implicitHeight: 42; color: Theme.card; icon: "chevron_right"; size: 24; onClicked: large.turn(1) }
        IconButton { anchors { right: parent.right; top: parent.top; margins: 12 } implicitWidth: 38; implicitHeight: 38; color: Theme.card; icon: "close"; size: 20; onClicked: large.on = false }
    }
}
