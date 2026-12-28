import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.components
import qs.services
import qs.modules.apps
import qs.modules.settings

// Ararya Fonts: see, find, install, remove and choose fonts (scripts/fonts.py)
AppWindow {
    id: win
    title: "Ararya Fonts"
    wide: 1080; tall: 700
    onQuit: Shell.fonts = false
    property var fonts: []
    property var shelf: []               // Google Fonts
    property var coding: []              // Nerd Fonts, from the Arch repositories or their makers
    property var defaults: ({})
    property var looks: ({})             // family: small preview
    property string trouble: ""
    property string news: ""
    property string busy: ""             // family being fetched
    property string sample: ""
    property int size: 30
    property var open: null              // family shown large
    readonly property var have: { const m = {}; for (const f of fonts) m[f.family] = f; return m; }
    // Qt learns new fonts only at the start, so a new one comes from its file
    readonly property var known: { const m = {}; for (const f of Qt.fontFamilies()) m[f] = true; return m; }
    readonly property string pangram: "Sphinx of black quartz, judge my vow"
    readonly property string script: Quickshell.shellPath("scripts/fonts.py")
    pages: [{ name: "Installed", icon: "font_download", body: here }, { name: "Get more", icon: "travel_explore", body: more }, { name: "Defaults", icon: "tune", body: uses }]
    mood: busy || work.running ? "work" : trouble ? "worry" : news ? "happy" : "idle"
    says: trouble || (busy ? `Setting the type for ${busy}` : news ? news : page === 0 ? (fonts.length ? `${fonts.length} families in the type case. Drop a font on this window to add it.` : "Opening the type case") : page === 1 ? "Free fonts to keep. A preview is only a few letters, the whole font comes when you install it." : "Pick what every app should speak with.")
    onPageChanged: { open = null; if (page === 1 && shelf.length === 0) { book.running = true; nerds.running = true; } }

    Process { id: list; running: true; command: ["python3", "-I", win.script, "list"]; stdout: StdioCollector { onStreamFinished: { try { const d = JSON.parse(text); if (Array.isArray(d)) { win.fonts = d; if (win.open) win.open = d.find(f => f.family === win.open.family) ?? null; } } catch (e) {} } } }
    Process { id: uses_; running: true; command: ["python3", "-I", win.script, "defaults"]; stdout: StdioCollector { onStreamFinished: { try { win.defaults = JSON.parse(text); } catch (e) {} } } }
    Process { id: book; command: ["python3", "-I", win.script, "catalog"]; stdout: StdioCollector { onStreamFinished: { try { const d = JSON.parse(text); if (Array.isArray(d)) { win.shelf = d; win.trouble = ""; } else win.trouble = d.error; } catch (e) {} } } }
    Process { id: nerds; command: ["python3", "-I", win.script, "nerd"]; stdout: StdioCollector { onStreamFinished: { try { const d = JSON.parse(text); if (Array.isArray(d)) win.coding = d; } catch (e) {} } } }
    Process {
        id: work
        property string what
        stdout: StdioCollector {
            onStreamFinished: {
                let r = { error: "Stopped unexpectedly" };
                try { r = JSON.parse(text); } catch (e) {}
                win.busy = "";
                win.trouble = r.error ?? "";
                const n = r.families ?? [];
                if (r.sans) win.defaults = r;
                win.news = n.length === 0 ? "" : work.what === "remove" ? `${n[0]} is in the trash. You can take it back from there.` : n.length === 1 ? `${n[0]} is in the type case. New windows can use it.` : `${n.length} families added.`;
                list.running = true; uses_.running = true; if (work.what === "patched") nerds.running = true;
            }
        }
    }
    function run(name, ...a) { if (work.running) return; work.what = a[0]; busy = name; trouble = ""; news = ""; work.command = ["python3", "-I", script, ...a]; work.running = true; }
    // previews, asked for when a row comes into view
    property var asked: ({})
    Process {
        id: peek
        running: win.page === 1
        stdinEnabled: true
        command: ["setpriv", "--pdeathsig", "TERM", "python3", "-I", win.script, "peeks"]
        stdout: SplitParser { onRead: line => { try { const r = JSON.parse(line); win.found[r.family] = r; gather.restart(); } catch (e) {} } }
        onRunningChanged: win.asked = {}
    }
    property var found: ({})
    Timer { id: gather; interval: 60; onTriggered: win.looks = Object.assign({}, win.found) }
    function want(family) { if (!peek.running || asked[family] || found[family]) return; asked[family] = true; peek.write(family + "\n"); }
    function human(b) { return b >= 1e6 ? (b / 1e6).toFixed(b < 1e7 ? 1 : 0) + " MB" : Math.max(1, Math.round(b / 1e3)) + " kB"; }

    component Filters: Row {
        id: filters
        property var options
        property string value
        signal picked(string v)
        spacing: 6
        Repeater {
            model: filters.options
            Rectangle {
                id: chip
                required property var modelData
                readonly property bool on: filters.value === modelData.id
                width: word.implicitWidth + 26; height: 34; radius: on ? 17 : 11; color: on ? Theme.accent : Theme.card
                Behavior on color { CAnim {} }
                Behavior on radius { Anim { type: Anim.FastSpatial } }
                Label { id: word; anchors.centerIn: parent; text: chip.modelData.name; bold: chip.on; color: chip.on ? Theme.accentText : Theme.variant }
                StateLayer { tint: chip.on ? Theme.accentText : Theme.text; onClicked: filters.picked(chip.modelData.id) }
            }
        }
    }
    component Tag: Rectangle {
        property alias text: t.text
        width: t.implicitWidth + 16; height: 20; radius: 10; color: Theme.surface
        Label { id: t; anchors.centerIn: parent; font.pixelSize: Theme.px(11); color: Theme.variant }
    }
    // text in a font that may be newer than the shell
    component Shown: Text {
        id: shown
        property var of: null
        readonly property bool fresh: !!of && !win.known[of.family]
        FontLoader { id: file; source: shown.fresh && shown.of.files?.length ? Files.url(shown.of.files.find(f => /regular|\[/i.test(f)) ?? shown.of.files[0]) : "" }
        font.family: fresh ? file.font.family : of?.family ?? ""
        color: Theme.text; elide: Text.ElideRight; maximumLineCount: 1; textFormat: Text.PlainText
    }
    // files dropped anywhere
    DropArea {
        id: drop
        parent: win.contentItem; anchors.fill: parent; z: 5
        keys: ["text/uri-list"]
        onDropped: ev => { const f = ev.urls.map(u => decodeURIComponent(String(u))).filter(u => u.startsWith("file://")).map(u => u.slice(7)); if (f.length) { win.page = 0; win.run("your fonts", "install", ...f); } }
        Rectangle {
            anchors { fill: parent; margins: 12 } radius: 26
            visible: opacity > 0; opacity: drop.containsDrag ? 1 : 0; color: Qt.alpha(Theme.base, 0.9); border { width: 2; color: Theme.accent }
            Behavior on opacity { Anim { type: Anim.Effects } }
            Column { anchors.centerIn: parent; spacing: 10
                Icon { anchors.horizontalCenter: parent.horizontalCenter; text: "place_item"; size: 54; color: Theme.accent }
                Label { text: "Drop to install"; font.pixelSize: Theme.px(18); bold: true } }
        }
    }
    heading: [
        Btn { visible: win.page === 0 && !win.open; icon: "add"; word: "Install from file"; main: true; onClicked: win.run("your fonts", "choose") },
        Btn { visible: win.page === 0 && !!win.open; icon: "arrow_back"; word: "All fonts"; onClicked: win.open = null }
    ]

    Component {
        id: here
        Item {
            id: page0
            property string kind: ""
            readonly property var rows: {
                const q = find.text.trim().toLowerCase(), k = kind;
                return win.fonts.filter(f => (q === "" || f.family.toLowerCase().includes(q)) && (k === "" ? true : k === "own" ? f.own : k === "nerd" ? f.nerd : k === "variable" ? f.variable : f.kind === k)).map(f => f.family);
            }
            Column {
                anchors.fill: parent; spacing: 12
                visible: !win.open
                Row {
                    spacing: 8
                    Field { id: find; width: 230; implicitHeight: 40; radius: 20; color: Theme.card; hint: "Search" }
                    Field { width: parent.parent.width - 238; implicitHeight: 40; radius: 20; color: Theme.card; hint: "Your own text, to compare"; input.onTextChanged: win.sample = text }
                }
                Row {
                    spacing: 14; width: parent.width
                    Filters { id: chips; value: page0.kind; onPicked: v => page0.kind = v; options: [{ id: "", name: "All" }, { id: "own", name: "Yours" }, { id: "sans", name: "Sans" }, { id: "serif", name: "Serif" }, { id: "mono", name: "Mono" }, { id: "nerd", name: "Nerd" }, { id: "variable", name: "Variable" }] }
                    Icon { anchors.verticalCenter: parent.verticalCenter; text: "format_size"; size: 20; color: Theme.dim }
                    Slider { width: parent.width - chips.width - 48; anchors.verticalCenter: parent.verticalCenter; value: (win.size - 14) / 50; onMoved: v => win.size = Math.round(14 + v * 50) }
                }
                ListView {
                    id: list0
                    width: parent.width; height: parent.height - y; clip: true; spacing: 8; cacheBuffer: 200
                    boundsBehavior: Flickable.StopAtBounds
                    model: ScriptModel { values: page0.rows }
                    delegate: Rectangle {
                        id: row
                        required property string modelData
                        readonly property var f: win.have[modelData] ?? null
                        width: ListView.view?.width ?? 0; height: 46 + win.size * 1.5; radius: 20; color: Theme.card
                        Shown { x: 20; y: 12; width: parent.width - 40; height: win.size * 1.45; verticalAlignment: Text.AlignVCenter; of: row.f; text: win.sample || win.pangram; font.pixelSize: win.size }
                        Row {
                            x: 20; anchors { bottom: parent.bottom; bottomMargin: 11 } spacing: 8
                            Label { text: row.modelData; color: Theme.variant; font.pixelSize: Theme.px(12); anchors.verticalCenter: parent.verticalCenter }
                            Tag { visible: !!row.f?.own; text: "Yours" }
                            Tag { visible: !!row.f?.variable; text: "Variable" }
                            Tag { visible: (row.f?.styles.length ?? 0) > 1; text: (row.f?.styles.length ?? 0) + " styles" }
                        }
                        StateLayer { onClicked: win.open = row.f }
                    }
                }
            }
            Label { visible: !win.open && page0.rows.length === 0 && win.fonts.length > 0; anchors.centerIn: parent; text: page0.kind === "own" && find.text === "" ? "Fonts you add show up here" : "No font like that here"; color: Theme.dim }
            Loader { anchors.fill: parent; active: !!win.open; sourceComponent: one }
        }
    }
    Component {
        id: one
        Flickable {
            id: big
            readonly property var f: win.open ?? ({ family: "", styles: [], files: [], packs: [], size: 0 })
            property bool sure: false
            readonly property bool used: Config.s.font === f.family || Config.s.termFont === f.family
            contentHeight: col.height + 20; clip: true; boundsBehavior: Flickable.StopAtBounds
            Column {
                id: col
                width: parent.width; spacing: 12
                Enter { of: col; dy: 30 }
                Rectangle {
                    width: parent.width; height: 178; radius: 28; color: Theme.selected
                    Shown { x: 28; y: 18; width: parent.width - 56; height: 92; verticalAlignment: Text.AlignVCenter; of: win.open; text: big.f.family; font.pixelSize: 60; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 20; color: Theme.selectedText }
                    Label { x: 28; y: 116; color: Theme.selectedText; text: [big.f.variable ? "Variable, every weight" : big.f.styles.length + (big.f.styles.length === 1 ? " style" : " styles"), win.human(big.f.size), big.f.own ? "Added by you" : big.f.packs.length ? "From the package " + big.f.packs.join(", ") : ""].filter(x => x).join("  \u00b7  "); width: parent.width - 56; elide: Text.ElideRight }
                }
                Flow {
                    width: parent.width; spacing: 8
                    Btn { implicitHeight: 40; radius: 20; icon: Config.s.font === big.f.family ? "check" : "dashboard"; word: "Shell"; main: Config.s.font === big.f.family; onClicked: Config.s.font = big.f.family }
                    Btn { implicitHeight: 40; radius: 20; visible: big.f.kind === "mono"; icon: Config.s.termFont === big.f.family ? "check" : "terminal"; word: "Terminal"; main: Config.s.termFont === big.f.family; onClicked: Config.s.termFont = big.f.family }
                    Btn { implicitHeight: 40; radius: 20; readonly property string role: big.f.kind === "mono" ? "mono" : big.f.kind === "serif" ? "serif" : "sans"; readonly property bool on: win.defaults[role]?.family === big.f.family; icon: on ? "check" : "apps"; word: "Default of apps"; main: on; onClicked: win.run("your apps", "default", role, on ? "" : big.f.family) }
                    Btn {
                        implicitHeight: 40; radius: 20; visible: big.f.own && !big.used
                        icon: "delete"; danger: big.sure; word: big.sure ? "Yes, move to trash" : "Delete"
                        onClicked: if (big.sure) { big.sure = false; win.run(big.f.family, "remove", big.f.family); } else { big.sure = true; calm.restart(); }
                        Timer { id: calm; interval: 4000; onTriggered: big.sure = false }
                    }
                    Btn { implicitHeight: 40; radius: 20; visible: !big.f.own && big.f.packs.length > 0 && !big.used; icon: "delete"; word: "Remove package"; onClicked: Jobs.run("Removing " + big.f.family, ["sudo", "pacman", "-Rs", "--", ...big.f.packs], { only: ["pacman"] }) }
                    Btn { implicitHeight: 40; radius: 20; icon: "folder_open"; word: "Files"; onClicked: Quickshell.execDetached(["gio", "open", big.f.files[0].replace(/\/[^/]*$/, "")]) }
                }
                Label { visible: !big.f.own && big.f.packs.length > 0; text: { const n = win.fonts.filter(x => x.packs.some(p => big.f.packs.includes(p))).length; return big.used ? "In use by the shell. Choose another one before you delete it." : n > 1 ? `The package brings ${n} families. They go together.` : "Pacman asks for your password and shows what goes."; } color: Theme.dim; font.pixelSize: Theme.px(12); width: parent.width; elide: Text.ElideRight }
                Rectangle {
                    width: parent.width; height: sizes.height + 36; radius: 24; color: Theme.card
                    Column {
                        id: sizes; x: 24; y: 18; width: parent.width - 48; spacing: 10
                        Repeater {
                            model: [13, 18, 26, 38, 54]
                            Row {
                                id: line
                                required property int modelData
                                spacing: 18
                                Label { width: 22; anchors.verticalCenter: parent.verticalCenter; text: line.modelData; color: Theme.dim; font.pixelSize: Theme.px(11) }
                                Shown { width: sizes.width - 40; of: win.open; text: win.sample || win.pangram; font.pixelSize: line.modelData }
                            }
                        }
                    }
                }
                Label { visible: weights.count > 1; leftPadding: 6; text: big.f.variable ? "Weights" : "Styles"; color: Theme.accent; bold: true }
                Grid {
                    columns: 3; spacing: 8
                    Repeater {
                        id: weights
                        model: big.f.variable ? [["Light", 300], ["Regular", 400], ["Medium", 500], ["Semibold", 600], ["Bold", 700], ["Black", 900]] : big.f.styles.slice(0, 30).map(s => [s, 0])
                        Rectangle {
                            id: style
                            required property var modelData
                            width: (col.width - 16) / 3; height: 82; radius: 20; color: Theme.card
                            Text {
                                x: 18; y: 12; width: parent.width - 36; elide: Text.ElideRight; color: Theme.text; textFormat: Text.PlainText; text: "Aa Gg 123"
                                font: big.f.variable ? Qt.font({ family: big.f.family, pixelSize: 26, weight: style.modelData[1], variableAxes: { wght: style.modelData[1] } }) : Qt.font({ family: big.f.family, pixelSize: 26, styleName: style.modelData[0] })
                            }
                            Label { x: 18; anchors { bottom: parent.bottom; bottomMargin: 10 } width: parent.width - 36; elide: Text.ElideRight; text: style.modelData[0]; color: Theme.dim; font.pixelSize: Theme.px(12) }
                        }
                    }
                }
                Label { leftPadding: 6; text: "Characters"; color: Theme.accent; bold: true }
                Rectangle {
                    width: parent.width; height: chars.height + 36; radius: 24; color: Theme.card
                    Flow {
                        id: chars; x: 18; y: 18; width: parent.width - 36; spacing: 4
                        Repeater {
                            model: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789&@#%!?()[]{}/*+-=<>$\u20ac\u00a3\u00e9\u00fc\u00f1\u00e7".split("").concat(big.f.nerd ? ["\uf121", "\ue702", "\uf09b", "\ue718", "\ue7a8", "\uf07b", "\ue0b0", "\uf0f3"] : [])
                            Shown { required property string modelData; width: 38; height: 40; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; elide: Text.ElideNone; of: win.open; text: modelData; font.pixelSize: 22 }
                        }
                    }
                }
            }
        }
    }
    Component {
        id: more
        Item {
            id: page1
            property string kind: ""
            readonly property bool nerd: kind === "nerd"
            readonly property var rows: { const q = find1.text.trim().toLowerCase(), k = kind; return (k === "nerd" ? win.coding : win.shelf.filter(f => k === "" || f.kind === k)).filter(f => q === "" || f.family.toLowerCase().includes(q)); }
            Column {
                anchors.fill: parent; spacing: 12
                Field { id: find1; width: parent.width; implicitHeight: 42; radius: 21; color: Theme.card; hint: page1.nerd ? "Search coding fonts" : `Search ${win.shelf.length || ""} free fonts` }
                Filters { value: page1.kind; onPicked: v => page1.kind = v; options: [{ id: "", name: "Popular" }, { id: "sans", name: "Sans" }, { id: "serif", name: "Serif" }, { id: "display", name: "Display" }, { id: "hand", name: "Handwriting" }, { id: "mono", name: "Mono" }, { id: "nerd", name: "Coding, with icons" }] }
                ListView {
                    width: parent.width; height: parent.height - y; clip: true; spacing: 8
                    boundsBehavior: Flickable.StopAtBounds
                    model: ScriptModel { values: page1.rows; objectProp: "family" }
                    delegate: Rectangle {
                        id: item
                        required property var modelData
                        readonly property bool pack: !!modelData.pack || web
                        readonly property bool web: !!modelData.file        // from the makers, where the distribution has no packages of them
                        readonly property var look: win.looks[modelData.family] ?? null
                        readonly property bool here: pack ? modelData.have || !web && win.fonts.some(f => f.packs.includes(modelData.pack)) : !!win.have[modelData.family]
                        width: ListView.view?.width ?? 0; height: 88; radius: 22; color: Theme.card
                        Component.onCompleted: if (!pack) win.want(modelData.family)
                        FontLoader { id: peeked; source: item.look?.path ? Files.url(item.look.path) : "" }
                        Text {
                            x: 22; y: 10; width: parent.width - 200; height: 46; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
                            textFormat: Text.PlainText; text: item.modelData.family; color: Theme.text; font.pixelSize: 29
                            font.family: item.look?.path ? peeked.font.family : Theme.textFont
                            opacity: item.pack || item.look ? 1 : 0.25
                            Behavior on opacity { Anim { type: Anim.Effects } }
                        }
                        Label { x: 22; anchors { bottom: parent.bottom; bottomMargin: 12 } width: parent.width - 200; elide: Text.ElideRight; color: Theme.dim; font.pixelSize: Theme.px(12); text: (item.web ? [item.modelData.note] : item.pack ? [item.modelData.pack, win.human(item.modelData.size)] : [item.modelData.family, item.modelData.styles + (item.modelData.styles === 1 ? " style" : " styles"), "by " + item.modelData.by]).join("  \u00b7  ") }
                        Btn {
                            anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
                            enabled: !item.here && !work.running
                            main: !item.here; icon: item.here ? "check" : win.busy === item.modelData.family ? "hourglass_top" : "download"; word: item.here ? "Installed" : win.busy === item.modelData.family ? "Getting it" : "Install"
                            onClicked: if (item.web) win.run(item.modelData.family, "patched", item.modelData.file); else if (item.pack) Jobs.install(item.modelData.family, [item.modelData.pack]); else win.run(item.modelData.family, "get", item.modelData.family)
                        }
                    }
                }
            }
            Connections { target: Jobs; function onEnded(j) { list.running = true; } }
            Label { anchors.centerIn: parent; visible: page1.rows.length === 0; text: book.running || nerds.running ? "Opening the catalogue" : win.shelf.length === 0 && !page1.nerd ? win.trouble : "Nothing with that name"; color: Theme.dim }
        }
    }
    Component {
        id: uses
        Column {
            spacing: 14
            Repeater {
                model: [{ id: "shell", name: "Ararya Shell", note: "Bar, panels and these apps" }, { id: "term", name: "Terminal", note: "kitty and Neovim" }, { id: "sans", name: "Apps", note: "Menus and buttons, and pages that ask for sans" }, { id: "serif", name: "Reading", note: "Documents and pages that ask for serif" }, { id: "mono", name: "Code", note: "Editors and pages that ask for monospace" }]
                Rectangle {
                    id: use
                    required property var modelData
                    readonly property string now: modelData.id === "shell" ? Config.s.font : modelData.id === "term" ? Config.s.termFont : win.defaults[modelData.id]?.family ?? ""
                    width: parent.width; height: 104; radius: 26; color: Theme.card
                    Label { x: 24; y: 16; text: use.modelData.name; color: Theme.accent; bold: true }
                    Label { anchors { right: parent.right; rightMargin: 24; top: parent.top; topMargin: 16 } text: use.modelData.note; color: Theme.dim; font.pixelSize: Theme.px(12) }
                    Shown { x: 24; y: 42; width: parent.width - 250; height: 46; verticalAlignment: Text.AlignVCenter; of: win.have[use.now] ?? ({ family: use.now, files: [] }); text: use.now; font.pixelSize: 28 }
                    Row {
                        anchors { right: parent.right; rightMargin: 20; bottom: parent.bottom; bottomMargin: 18 } spacing: 8
                        Btn { visible: !!win.defaults[use.modelData.id]?.own; icon: "restart_alt"; word: "Reset"; onClicked: win.run("your apps", "default", use.modelData.id, "") }
                        Btn { icon: "swap_horiz"; word: "Change"; onClicked: { win.hint = use.modelData.id; pick.open(); } }
                    }
                }
            }
        }
    }
    // choosing from all fonts
    property string hint: ""
    Rectangle {
        id: pick
        parent: win.contentItem; anchors.fill: parent; z: 4
        color: Qt.alpha(Theme.base, 0.75)
        property bool shown: false
        function open() { shown = true; search.text = ""; search.take(); }
        visible: opacity > 0; opacity: shown ? 1 : 0
        Behavior on opacity { Anim { type: Anim.Effects } }
        MouseArea { anchors.fill: parent; onClicked: pick.shown = false }
        Rectangle {
            id: sheet
            anchors.centerIn: parent; width: 520; height: 560; radius: 30; color: Theme.card
            scale: pick.shown ? 1 : 0.92
            Behavior on scale { Anim { type: Anim.FastSpatial } }
            MouseArea { anchors.fill: parent }
            Field { id: search; x: 20; y: 20; width: parent.width - 40; implicitHeight: 42; radius: 21; hint: "Search"; input.Keys.onEscapePressed: pick.shown = false }
            ListView {
                x: 20; y: 76; width: parent.width - 40; height: parent.height - 96; clip: true; boundsBehavior: Flickable.StopAtBounds
                model: ScriptModel { values: pick.shown ? win.fonts.filter(f => f.kind !== "emoji" && f.kind !== "symbol" && (win.hint !== "term" && win.hint !== "mono" || f.kind === "mono") && f.family.toLowerCase().includes(search.text.trim().toLowerCase())).map(f => f.family) : [] }
                delegate: Item {
                    id: opt
                    required property string modelData
                    width: ListView.view?.width ?? 0; height: 48
                    Shown { x: 16; width: parent.width - 32; height: 48; verticalAlignment: Text.AlignVCenter; of: win.have[opt.modelData] ?? null; text: opt.modelData; font.pixelSize: 19 }
                    StateLayer { radius: 16; onClicked: { pick.shown = false; if (win.hint === "shell") Config.s.font = opt.modelData; else if (win.hint === "term") Config.s.termFont = opt.modelData; else win.run("your apps", "default", win.hint, opt.modelData); } }
                }
            }
        }
    }
}
