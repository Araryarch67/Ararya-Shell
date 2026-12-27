import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.components
import qs.services
import qs.modules.apps
import qs.modules.auth
import qs.modules.settings
import qs.modules.dialogs

// Ararya Runner: a double click on an .exe, .msi, .apk or .dmg ends up here (scripts/runner.py)
AppWindow {
    id: win
    title: "Ararya Runner"
    wide: 1000; tall: 680
    onQuit: Shell.runner = false
    readonly property string script: Quickshell.shellPath("scripts/runner.py")
    readonly property var info: Ways.info
    readonly property bool known: Ways.known
    onInfoChanged: choose()
    property var file: null               // what is in the file that was opened
    property bool looking: false
    property string layer: ""             // wine or proton, for this file
    property string phone: ""             // the Android machine; empty makes a new one
    property bool agreed: false           // to the terms of Google
    readonly property var google: Ways.google
    readonly property var now: Ways.now
    property string trouble: ""
    property string news: ""
    property string asked: ""             // the way whose card is open in Settings
    property string open: ""              // program with its options shown
    readonly property var going: file && page === 0 ? now[file.id] ?? null : null
    readonly property bool busy: !!going && !going.end
    readonly property string way: !file ? "" : file.kind === "windows" ? layer : file.kind
    readonly property bool off: !!file && known && !Ways.on(way)      // nobody turned this on yet
    readonly property var fits: file && file.kind === "android" ? info.phones.filter(p => p.api >= file.least && (file.api !== "30" || p.api === 30)) : []
    pages: [{ name: "Open", icon: "play_circle", title: file ? file.name : "Open a file", body: openPage }, { name: "Programs", icon: "apps", title: "Your programs", body: shelfPage }, { name: "Settings", icon: "tune", body: setPage }]
    mood: busy || looking || act.running ? "work" : trouble || going?.step === "failed" ? "worry" : news || going?.step === "done" ? "happy" : "idle"
    says: trouble || (looking ? "Let me see what is in it" : busy ? (going.step === "run" ? "Have fun. You can close this window" : "You can close this window, it goes on") : going?.step === "failed" ? "Do not give up yet, there is more to try" : going?.step === "done" ? "Insert coin to go on" : news ? news : page === 0 ? (file?.trouble ? "This one does not fit in our machines" : off ? "This kind is still off. You choose what comes into the arcade" : file ? "Never seen this one. Do you know where it comes from?" : "Bring me an .exe, .msi, .apk or .dmg. A double click in Files works too") : page === 1 ? (info.programs.length ? "Pick one, or find them in the app menu" : "Nothing here yet") : "Turn on only what you use")
    onPageChanged: { trouble = ""; news = ""; if (page !== 2) asked = ""; }

    function cmd(...a) { return ["env", "ARARYA_WINDOW=1", "python3", "-I", script, ...a]; }
    function reply(text, f) { try { const r = JSON.parse(text.trim().split("\n").pop()); if (r.error) win.trouble = r.error; else f(r); } catch (e) { win.trouble = "Stopped unexpectedly"; } }
    function take() { if (Shell.runFile) { const f = Shell.runFile; Shell.runFile = ""; if (f === "ways") page = 2; else show(f); } }
    function show(path) { page = 0; trouble = ""; news = ""; file = null; agreed = false; looking = true; peek.running = false; peek.command = cmd("look", path); peek.running = true; }
    Component.onCompleted: { Ways.shown++; take(); }
    Component.onDestruction: Ways.shown--
    Connections { target: Shell; function onRunFileChanged() { win.take(); } }
    Process { id: peek; stdout: StdioCollector { onStreamFinished: { if (!text) return; win.looking = false; win.reply(text, r => { win.file = r; win.layer = win.info.programs.find(p => p.id === r.id)?.layer ?? r.layer ?? ""; win.choose(); if (r.kind === "android") Ways.versions(); }); } } }
    function choose() { if (file?.kind === "android") phone = fits[0]?.name ?? ""; }
    Process {
        id: act
        property var done: null
        stdout: StdioCollector { onStreamFinished: win.reply(text, r => { if (r.needs) { win.need(r.needs); return; } if (act.done) act.done(r); Ways.refresh(); }) }
    }
    function run(done, ...a) { if (act.running) return; trouble = ""; news = ""; act.done = done; act.command = cmd(...a); act.running = true; }
    function need(packs) { Jobs.install("Getting " + packs.join(", "), packs, "runner"); }
    function go() {
        if (file.kind !== "android") run(null, "run", file.file, JSON.stringify({ layer: layer }));
        else run(null, "run", file.file, JSON.stringify(phone ? { machine: phone } : { fetch: true, api: file.api, accept: agreed }));
    }
    function home(p) { return p.replace(/^\/home\/[^/]+/, "~"); }
    function explain(s) { Shell.help(`A ${s.layer === "android" ? "phone app" : s.layer === "mac" ? "macOS app (Darling)" : "Windows program"} did not work with Ararya Runner (${s.layer}). Name: ${s.name}. It said: ${s.words}. What can I do, in simple steps?`); }

    FileDialog { id: ask; title: "A Windows, Android or macOS program"; nameFilters: ["Programs (*.exe *.msi *.apk *.dmg *.pkg *.EXE *.MSI *.APK *.DMG)", "All files (*)"]; onAccepted: win.show(String(selectedFile)) }
    heading: [Btn { visible: win.page === 0 && !!win.file && !win.busy; icon: "folder_open"; word: "Another file"; onClicked: ask.open() }]
    DropArea {
        id: drop
        parent: win.contentItem; anchors.fill: parent; z: 5
        keys: ["text/uri-list"]
        onDropped: ev => { if (ev.urls.length) win.show(String(ev.urls[0])); }
        Rectangle {
            anchors { fill: parent; margins: 12 } radius: 26
            visible: opacity > 0; opacity: drop.containsDrag ? 1 : 0; color: Qt.alpha(Theme.base, 0.9); border { width: 2; color: Theme.accent }
            Behavior on opacity { Anim { type: Anim.Effects } }
            Column { anchors.centerIn: parent; spacing: 10
                Icon { anchors.horizontalCenter: parent.horizontalCenter; text: "place_item"; size: 54; color: Theme.accent }
                Label { text: "Drop to open"; font.pixelSize: Theme.px(18); bold: true } }
        }
    }

    component Page: Flickable {
        id: flick
        default property alias rows: col.data
        contentHeight: col.height + 20; clip: true; boundsBehavior: Flickable.StopAtBounds
        Column { id: col; width: flick.width; spacing: 16 }
    }
    // the picture of a program, or a sign when it brought none
    component Face: Item {
        id: face
        property string icon
        property string kind
        Cookie { anchors.fill: parent; visible: art.status !== Image.Ready; bumps: face.kind === "android" ? 4 : face.kind === "mac" ? 5 : 7; depth: 0.14; color: Theme.selected }
        Icon { anchors.centerIn: parent; visible: art.status !== Image.Ready; text: face.kind === "android" ? "android" : face.kind === "mac" ? "laptop_mac" : "window"; size: face.width * 0.44; filled: true; color: Theme.selectedText }
        Image { id: art; anchors.fill: parent; source: face.icon ? Files.url(face.icon) : ""; sourceSize { width: 256; height: 256 } fillMode: Image.PreserveAspectFit; smooth: true; mipmap: true; cache: false }
    }
    component Sure: Btn {
        id: sure
        property string ask
        property string plain
        property bool really: false
        signal agreed()
        word: really ? ask : plain; danger: really
        onClicked: if (really) { really = false; agreed(); } else { really = true; calm.restart(); }
        Timer { id: calm; interval: 4000; onTriggered: sure.really = false }
    }

    Component {
        id: openPage
        Item {
            // nothing chosen yet
            Column {
                visible: !win.file; width: parent.width; spacing: 16
                Rectangle {
                    width: parent.width; height: 300; radius: 30; color: Theme.card
                    Column {
                        anchors.centerIn: parent; spacing: 14
                        Item {
                            anchors.horizontalCenter: parent.horizontalCenter; width: 92; height: 92
                            Cookie { anchors.fill: parent; bumps: 8; depth: 0.14; color: Theme.selected; NumberAnimation on rotation { from: 0; to: 360; duration: 24000; loops: Animation.Infinite; running: win.visible && !win.file } }
                            Icon { anchors.centerIn: parent; text: win.looking ? "hourglass_top" : "play_arrow"; size: 42; filled: true; color: Theme.selectedText }
                        }
                        Label { anchors.horizontalCenter: parent.horizontalCenter; text: win.looking ? "Looking inside" : "Drop a program here"; bold: true; font.pixelSize: Theme.px(20) }
                        Label { anchors.horizontalCenter: parent.horizontalCenter; text: "or double-click it in Files"; color: Theme.dim }
                        Btn { anchors.horizontalCenter: parent.horizontalCenter; implicitHeight: 42; radius: 21; main: true; icon: "folder_open"; word: "Choose a file"; onClicked: ask.open() }
                    }
                }
                Row {
                    width: parent.width; spacing: 12
                    Repeater {
                        model: Ways.list
                        Rectangle {
                            id: sort
                            required property var modelData
                            required property int index
                            readonly property bool on: Ways.on(modelData.id)
                            width: (parent.width - 36) / 4; height: 140; radius: 24; color: Theme.card
                            Enter { of: sort; order: sort.index + 1; dy: 24 }
                            Icon { x: 18; y: 18; text: sort.modelData.icon; size: 24; filled: true; color: sort.on ? Theme.accent : Theme.dim }
                            Rectangle { anchors { right: parent.right; rightMargin: 14 } y: 16; width: state.implicitWidth + 20; height: 26; radius: 13; color: sort.on ? Theme.accent : Theme.surface; Label { id: state; anchors.centerIn: parent; text: Ways.busy(sort.modelData.id) ? "Working" : sort.on ? "On" : "Turn on"; color: sort.on ? Theme.accentText : Theme.text; font.pixelSize: Theme.px(11) } }
                            Label { x: 18; y: 54; text: sort.modelData.name; bold: true; font.pixelSize: Theme.px(14) }
                            Label { x: 18; y: 76; width: parent.width - 36; wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight; text: sort.modelData.note; color: Theme.dim; font.pixelSize: Theme.px(12) }
                            StateLayer { radius: 24; onClicked: { win.asked = sort.on ? "" : sort.modelData.id; win.page = 2; } }
                        }
                    }
                }
            }
            Loader { anchors.fill: parent; active: !!win.file; sourceComponent: filePage }
        }
    }

    Component {
        id: filePage
        Page {
            id: one
            readonly property var f: win.file ?? ({ name: "", kind: "windows", size: 0, icon: "" })
            readonly property var s: win.going
            readonly property bool droid: f.kind === "android"
            readonly property bool fresh: s?.step === "done" && (s.new ?? []).length > 0       // just installed
            readonly property bool fetching: droid && win.phone === ""
            readonly property var offer: win.google?.versions?.find(v => v.id === f.api) ?? null
            readonly property bool mac: f.kind === "mac"
            readonly property string kind: droid ? "Android app" : mac ? "macOS app" : f.setup ? "Windows installer" : win.layer === "proton" ? "Windows game" : "Windows program"
            Rectangle {
                width: parent.width; height: hero.height + 48; radius: 30; color: Theme.card
                Row {
                    id: hero
                    x: 26; y: 24; width: parent.width - 52; spacing: 22
                    Face { width: 104; height: 104; icon: one.f.icon; kind: one.f.kind }
                    Column {
                        width: parent.width - 126; spacing: 5
                        Label { width: parent.width; elide: Text.ElideRight; text: one.f.name; bold: true; font.pixelSize: Theme.px(24) }
                        Label { width: parent.width; elide: Text.ElideRight; color: Theme.variant; text: [one.kind, one.f.maker ? "by " + one.f.maker : "", one.f.version, Files.size(one.f.size)].filter(x => x).join("  \u00b7  ") }
                        Label { width: parent.width; elide: Text.ElideMiddle; color: Theme.dim; font.pixelSize: Theme.px(12); text: one.f.site ? "Downloaded from " + one.f.site : win.home(one.f.file ?? "") }
                        Item { width: 1; height: 8 }
                        Row {
                            spacing: 10
                            Btn { visible: one.fresh; implicitHeight: 46; radius: 23; main: true; icon: "play_arrow"; word: "Open " + (win.info.programs.find(p => p.id === one.s?.new?.[0])?.name ?? "it"); onClicked: win.run(null, "start", one.s.new[0]) }
                            Btn {
                                visible: !win.busy && !one.f.trouble && win.known && !win.off
                                enabled: !act.running && !Jobs.has("runner") && (!one.fetching || win.agreed); opacity: enabled ? 1 : 0.5
                                implicitHeight: 46; radius: 23; main: !one.fresh
                                icon: Jobs.has("runner") ? "hourglass_top" : one.fetching ? "download" : one.f.setup || one.droid ? "install_desktop" : "play_arrow"
                                word: Jobs.has("runner") ? "Getting what it needs" : one.fetching ? "Set up Android and install" : one.s?.step === "failed" ? "Try again" : one.fresh ? "Install again" : one.f.setup || one.droid ? "Install" : "Open"
                                onClicked: win.go()
                            }
                            Btn { visible: win.busy; implicitHeight: 46; radius: 23; icon: "stop"; word: one.s?.step === "run" ? "Close it" : "Stop"; onClicked: win.run(null, "stop", one.f.id) }
                        }
                    }
                }
            }
            WayCard { visible: win.off && !one.f.trouble && !win.busy; way: win.way || "wine"; fixed: true; api: one.f.api ?? "" }
            // why it can not work at all
            Rectangle {
                visible: !!one.f.trouble; width: parent.width; height: no.height + 32; radius: 24; color: Theme.card
                Icon { x: 20; anchors.verticalCenter: parent.verticalCenter; text: "block"; size: 24; color: Theme.critical }
                Label { id: no; x: 58; y: 16; width: parent.width - 78; wrapMode: Text.WordWrap; text: one.f.trouble ?? "" }
            }
            // how far it is
            Rectangle {
                visible: !!one.s; width: parent.width; height: said.height + 32; radius: 24; color: one.s?.step === "failed" ? Theme.card : Theme.selected
                Column {
                    id: said
                    x: 20; y: 16; width: parent.width - 40; spacing: 12
                    Row {
                        width: parent.width; spacing: 12
                        Icon { id: sign; text: ({ failed: "error", done: "check_circle", run: "play_circle", install: "install_desktop", fetch: "download", remove: "delete" })[one.s?.step] ?? "hourglass_top"; size: 24; filled: true; color: one.s?.step === "failed" ? Theme.critical : Theme.selectedText }
                        Label { width: parent.width - 36; wrapMode: Text.WordWrap; anchors.verticalCenter: parent.verticalCenter; font.pixelSize: Theme.px(14); color: one.s?.step === "failed" ? Theme.text : Theme.selectedText; text: (one.s?.words ?? "") + (one.s?.step === "fetch" && one.s?.total ? `  \u00b7  ${Files.size(one.s.got)} of ${Files.size(one.s.total)}` : "") }
                    }
                    Rectangle {
                        id: rail
                        readonly property bool sure: one.s?.step === "fetch" && (one.s?.part_done ?? -1) >= 0
                        visible: win.busy && one.s?.step !== "run"; width: parent.width; height: 6; radius: 3; color: Qt.alpha(Theme.selectedText, 0.18); clip: true
                        Rectangle {
                            height: 6; radius: 3; color: Theme.accent; width: rail.sure ? parent.width * one.s.part_done : parent.width * 0.3
                            Behavior on width { enabled: rail.sure; Anim { type: Anim.Effects } }
                            SequentialAnimation on x { running: rail.visible && !rail.sure; loops: Animation.Infinite; onStopped: rail.children[0].x = 0
                                NumberAnimation { from: -rail.width * 0.3; to: rail.width; duration: 1500; easing.type: Easing.InOutQuad } }
                        }
                    }
                    Flow {
                        visible: !win.busy && one.s?.step === "failed"; width: parent.width; spacing: 10
                        Btn { visible: !!one.s?.part; main: true; icon: "extension"; word: "Get " + (one.s?.part?.name ?? "") + " and try again"; onClicked: win.run(null, "parts", one.f.id, one.s.part.verb) }
                        Btn { visible: one.f.kind === "windows" && !one.s?.part; icon: "swap_horiz"; word: win.layer === "wine" ? "Try with Proton" : "Try with Wine"; onClicked: { win.layer = win.layer === "wine" ? "proton" : "wine"; if (!win.off) win.go(); } }
                        Btn { visible: one.droid; icon: "developer_board"; word: "Open Ararya Emulator"; onClicked: Shell.emulator = true }
                        Btn { icon: "auto_awesome"; word: "Ask the Assistant"; onClicked: win.explain(one.s) }
                    }
                }
            }
            Group {
                visible: one.f.kind === "windows" && !one.f.trouble && !win.busy
                title: "Opened with"
                Item {
                    width: parent.width; height: which.height + hint.height + 38
                    Chips { id: which; x: 18; y: 14; width: parent.width - 36; value: win.layer; options: [{ name: "Wine", value: "wine" }, { name: "Proton", value: "proton" }]; onPicked: v => win.layer = v }
                    Label { id: hint; x: 18; anchors { top: which.bottom; topMargin: 10 } width: parent.width - 36; wrapMode: Text.WordWrap; color: Theme.dim; font.pixelSize: Theme.px(12); text: (win.layer === (one.f.layer ?? "") ? "Chosen for you. " : "") + (win.layer === "wine" ? "Best for everyday programs. Starts quickly" : "Best for games") }
                }
            }
            Group {
                visible: one.mac && !one.f.trouble && !win.busy && !win.off
                title: "Opened with Darling"
                SetRow { title: "This one may not open"; note: "Darling is young. Commands from macOS work well, but most apps with windows do not open yet. You can try, and throw it away again" }
            }
            Group {
                visible: one.droid && !win.busy && !win.off
                title: "Android"
                Item {
                    visible: win.fits.length > 0; width: parent.width; height: machines.height + 28
                    Chips { id: machines; x: 18; y: 14; width: parent.width - 36; value: win.phone; onPicked: v => win.phone = v; options: [...win.fits.map(p => ({ name: p.name + (p.on ? " (on)" : ""), value: p.name })), { name: "A new one", value: "" }] }
                }
                SetRow { visible: one.fetching; title: one.offer ? `${one.offer.name} is fetched once` : "Android is fetched once"; note: win.google?.error ? win.google.error : (one.offer ? `${Files.size(one.offer.size)} from Google. ` : "") + "After that, every app you open goes straight to it" + (one.f.api === "30" ? ". This app needs the older Android 11" : "") }
                SetRow {
                    visible: one.fetching; title: "I accept Google's terms for the Android SDK"; note: "Android and its emulator come straight from Google"
                    Btn { icon: "open_in_new"; word: "Read them"; onClicked: Qt.openUrlExternally("https://developer.android.com/studio/terms") }
                    Toggle { anchors.verticalCenter: parent.verticalCenter; on: win.agreed; onToggled: win.agreed = !win.agreed }
                }
            }
            Row {
                visible: !one.f.trouble && !win.busy && !one.s; x: 6; width: parent.width - 12; spacing: 10
                Icon { text: "shield"; size: 18; color: Theme.dim }
                Label { width: parent.width - 28; wrapMode: Text.WordWrap; color: Theme.dim; font.pixelSize: Theme.px(12); text: one.droid ? "Only install apps you trust. It stays inside Android and does not see your files here" : "Only open programs you trust. A " + (one.mac ? "macOS app" : "Windows program") + " can read and change your files, just like " + (one.mac ? "on a Mac" : "on Windows") }
            }
        }
    }

    Component {
        id: shelfPage
        Item {
            Column {
                anchors.centerIn: parent; spacing: 12; visible: win.known && win.info.programs.length === 0
                Icon { anchors.horizontalCenter: parent.horizontalCenter; text: "apps"; size: 54; color: Theme.dim }
                Label { anchors.horizontalCenter: parent.horizontalCenter; text: "What you open or install shows up here"; color: Theme.dim }
                Btn { anchors.horizontalCenter: parent.horizontalCenter; main: true; icon: "folder_open"; word: "Choose a file"; onClicked: ask.open() }
            }
            ListView {
                id: shelf
                anchors.fill: parent; clip: true; spacing: 10; boundsBehavior: Flickable.StopAtBounds
                model: ScriptModel { values: win.info.programs.map(p => p.id) }
                delegate: Rectangle {
                    id: row
                    required property string modelData
                    readonly property var p: win.info.programs.find(x => x.id === modelData) ?? ({ name: "", kind: "windows", exe: "", icon: "" })
                    readonly property var s: win.now[modelData] ?? null
                    readonly property bool on: !!s && !s.end
                    readonly property bool wide: win.open === modelData
                    width: shelf.width; height: wide ? 76 + more.height + 12 : 76; radius: 24; color: Theme.card; clip: true
                    Behavior on height { Anim { type: Anim.Decel; duration: 240 * Config.speed } }
                    Item {
                        width: parent.width; height: 76
                        StateLayer { radius: 24; onClicked: win.open = row.wide ? "" : row.modelData }
                        Face { x: 16; anchors.verticalCenter: parent.verticalCenter; width: 46; height: 46; icon: row.p.icon ?? ""; kind: row.p.kind }
                        Column {
                            x: 78; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 78 - side.width - 34; spacing: 3
                            Label { width: parent.width; elide: Text.ElideRight; text: row.p.name; bold: true; font.pixelSize: Theme.px(15) }
                            Label { width: parent.width; elide: Text.ElideRight; font.pixelSize: Theme.px(12); color: row.s?.step === "failed" ? Theme.critical : row.on ? Theme.accent : Theme.dim
                                text: row.on || row.s?.step === "failed" ? row.s.words : row.p.missing ? (row.p.kind === "android" ? "Its Android is gone" : "The file is gone") : [row.p.kind === "android" ? "Android app on " + row.p.machine : row.p.kind === "mac" ? "macOS, with Darling" : row.p.layer === "proton" ? "Windows, with Proton" : "Windows, with Wine", row.p.played ? "opened " + Files.when(row.p.played) : ""].filter(x => x).join("  \u00b7  ") }
                        }
                        Row {
                            id: side
                            anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } spacing: 8
                            Btn { implicitHeight: 40; radius: 20; visible: row.on; icon: "stop"; word: "Close it"; onClicked: win.run(null, "stop", row.modelData) }
                            Btn { implicitHeight: 40; radius: 20; visible: !row.on && !row.p.missing; main: true; icon: "play_arrow"; word: "Open"; onClicked: win.run(null, "start", row.modelData) }
                            Icon { anchors.verticalCenter: parent.verticalCenter; text: "expand_more"; size: 22; color: Theme.dim; rotation: row.wide ? 180 : 0; Behavior on rotation { Anim { type: Anim.Effects } } }
                        }
                    }
                    Column {
                        id: more
                        y: 76; width: parent.width; visible: row.wide
                        SetRow { title: "Name"; Field { width: 260; value: row.p.name; onAccepted: t => { if (t.trim() && t.trim() !== row.p.name) win.run(null, "set", row.modelData, JSON.stringify({ name: t.trim() })); } } }
                        SetRow { title: "In the app menu"; note: "Next to your other apps"; Toggle { anchors.verticalCenter: parent.verticalCenter; on: !!row.p.menu; onToggled: win.run(null, "set", row.modelData, JSON.stringify({ menu: !row.p.menu })) } }
                        SetRow { visible: row.p.kind === "windows" && !row.p.installed; title: "Opened with"; Chips { width: 170; value: row.p.layer ?? ""; options: [{ name: "Wine", value: "wine" }, { name: "Proton", value: "proton" }]; onPicked: v => win.run(null, "set", row.modelData, JSON.stringify({ layer: v })) } }
                        SetRow { visible: row.p.kind !== "android"; title: "Files"; note: win.home(row.p.folder ?? row.p.exe); Btn { icon: "folder_open"; word: "Open"; onClicked: Quickshell.execDetached(["gio", "open", row.p.folder ?? row.p.exe.replace(/\/[^/]*$/, "")]) } }
                        SetRow { title: row.p.installed ? "Uninstall" : "Remove it from here"; note: row.p.installed ? (row.p.kind === "android" ? "Takes the app and its data off Android" : row.p.kind === "mac" ? "The app goes to the trash" : "With the uninstaller it brought along") : "The file itself stays where it is"
                            Sure { enabled: !row.on; opacity: enabled ? 1 : 0.5; icon: "delete"; plain: row.p.installed ? "Uninstall" : "Remove"; ask: row.p.installed ? "Yes, uninstall" : "Yes, remove"; onAgreed: win.run(null, "remove", row.modelData) } }
                    }
                }
            }
        }
    }

    Component {
        id: setPage
        Page {
            Column {
                width: parent.width; spacing: 10
                Label { leftPadding: 18; text: "What Runner opens"; color: Theme.accent; bold: true }
                Repeater { model: Ways.list; WayCard { required property var modelData; way: modelData.id; wide: win.asked === modelData.id } }
                Label { leftPadding: 18; width: parent.width - 18; wrapMode: Text.WordWrap; text: "Everything is off until you turn it on. Turning one off keeps what it fetched"; color: Theme.dim; font.pixelSize: Theme.px(12) }
            }
            Group {
                title: "Double click"
                SetRow {
                    title: "Open .exe, .msi, .apk and .dmg with Ararya Runner"; note: win.info.default ? "On. Files opens them here" : "Another app opens some of them now"
                    Btn { visible: !win.info.default; main: true; icon: "check"; word: "Use Runner"; onClicked: win.run(null, "default", "on") }
                    Icon { visible: win.info.default; anchors.verticalCenter: parent.verticalCenter; text: "check_circle"; filled: true; size: 24; color: Theme.accent }
                }
            }
            Group {
                visible: Ways.on("wine") || Ways.on("proton")
                title: "Windows"
                SetRow {
                    title: "Size and letters that fit this screen"; note: `Drawn at ${win.info.scale}%. Turn it off when a program looks blurry or too large. Counts from the next start`
                    Toggle { anchors.verticalCenter: parent.verticalCenter; on: win.info.look; onToggled: win.run(null, "fit", win.info.look ? "off" : "on") }
                }
                SetRow {
                    visible: Ways.on("wine"); title: "DirectX through Vulkan"; note: Ways.trouble.wine || (Ways.busy("wine") ? (Ways.going("wine")?.words ?? "One moment") : "DXVK and VKD3D-Proton, for programs opened with Wine. Turn it off when a program stays black. Proton always has them")
                    Toggle { visible: !Ways.busy("wine"); anchors.verticalCenter: parent.verticalCenter; on: win.info.direct; onToggled: Ways.direct(win.info.direct ? "off" : "on") }
                }
                SetRow { title: "Something hangs"; note: "Closes every Windows program at once, also one without a window. What was not saved is lost"; Sure { icon: "cancel"; plain: "Close all"; ask: "Yes, close all"; onAgreed: win.run(r => win.news = r.closed ? "Closed" : "Nothing was running", "quit") } }
                SetRow { visible: !win.info.tricks; title: "Missing parts"; note: "winetricks fetches what a program lacks, such as Visual C++"; Btn { icon: "download"; word: "Install"; onClicked: win.need(["winetricks"]) } }
            }
            Group {
                visible: Object.values(win.info.rooms).some(r => r) || win.info.phones.length > 0
                title: "Start over"
                Repeater {
                    model: [{ id: "wine", name: "The Windows of Wine" }, { id: "proton", name: "The Windows of Proton" }, { id: "mac", name: "The macOS of Darling" }].filter(r => win.info.rooms[r.id])
                    SetRow {
                        id: way
                        required property var modelData
                        title: modelData.name; note: "What is installed in it goes to the trash, and a new one is made when you need it"
                        Sure { icon: "restart_alt"; plain: "Start over"; ask: "Yes, to the trash"; onAgreed: win.run(() => win.news = "Swept clean. The old one is in the trash", "fresh", way.modelData.id) }
                    }
                }
                SetRow { visible: win.info.phones.length > 0; title: win.info.phones.map(p => p.name).join(", "); note: "Memory, size and more are set in Ararya Emulator"; Btn { icon: "developer_board"; word: "Ararya Emulator"; onClicked: Shell.emulator = true } }
            }
        }
    }
}
