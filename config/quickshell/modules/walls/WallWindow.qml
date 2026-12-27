import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services
import qs.modules.apps
import qs.modules.settings
import qs.modules.background

// Wallpapers: your own, and more to download from JaKooLit's Wallpaper-Bank (scripts/walls.py)
AppWindow {
    id: win
    title: "Wallpapers"
    wide: 1080; tall: 700
    onQuit: Shell.walls = false
    property var bank: []
    property var small: ({})
    property var chosen: ({})
    property string trouble: ""
    property string news: ""
    property real part: -1
    readonly property var picked: bank.filter(w => chosen[w.path] && !w.have)
    readonly property string script: Quickshell.shellPath("scripts/walls.py")
    page: Shell.wallsPage
    pages: [{ name: "Yours", icon: "photo_library", body: mine }, { name: "Style", icon: "grid_view", body: style }, { name: "Get more", icon: "travel_explore", body: more }]
    mood: part >= 0 ? "work" : trouble ? "worry" : news ? "happy" : "idle"
    says: trouble || (part >= 0 ? "Carrying the posters in" : news || (page === 0 ? "Pick one and I hang it up right away." : page === 1 ? "The same poster, but made of something else." : "These come from JaKooLit's Wallpaper-Bank. The pictures belong to the people who made them."))
    onPageChanged: { trouble = ""; if (page === 2 && !bank.length) book.running = true; if (page === 0) Wallpapers.refresh(); }
    Component.onCompleted: { Wallpapers.refresh(); if (page === 2) book.running = true; }
    Process { id: book; command: ["python3", "-I", win.script, "catalog"]; stdout: StdioCollector { onStreamFinished: { try { const d = JSON.parse(text); if (Array.isArray(d)) win.bank = d; else win.trouble = d.error; } catch (e) {} } } }
    property var asked: ({})
    property var found: ({})
    Process {
        id: peek
        running: win.page === 2
        stdinEnabled: true
        command: ["setpriv", "--pdeathsig", "TERM", "python3", "-I", win.script, "thumbs"]
        stdout: SplitParser { onRead: line => { try { const r = JSON.parse(line); win.found[r.path] = r.small || "none"; gather.restart(); } catch (e) {} } }
        onRunningChanged: win.asked = {}
    }
    Timer { id: gather; interval: 80; onTriggered: win.small = Object.assign({}, win.found) }
    function want(path) { if (!peek.running || asked[path] || found[path]) return; asked[path] = true; peek.write(path + "\n"); }
    Process {
        id: load
        stdout: SplitParser {
            onRead: line => {
                let r; try { r = JSON.parse(line); } catch (e) { return; }
                if (!r.done) { win.part = r.total ? r.got / r.total : 0; return; }
                win.trouble = r.error ?? "";
                win.news = r.files.length ? `${r.files.length === 1 ? "One poster" : r.files.length + " posters"} for your wall. They are under Yours.` : "";
                win.chosen = {}; book.running = true; Wallpapers.refresh();
            }
        }
        onRunningChanged: if (!running) win.part = -1
    }
    function human(b) { return b >= 1e9 ? (b / 1e9).toFixed(1) + " GB" : Math.max(1, Math.round(b / 1e6)) + " MB"; }
    heading: [
        Label { visible: win.page === 2 && win.picked.length > 0 && win.part < 0; height: 34; verticalAlignment: Text.AlignVCenter; text: `${win.picked.length} chosen, ${win.human(win.picked.reduce((n, w) => n + w.size, 0))}`; color: Theme.variant },
        Btn { visible: win.page === 2 && (win.picked.length > 0 || win.part >= 0); main: win.part < 0; icon: win.part >= 0 ? "close" : "download"; word: win.part >= 0 ? `Stop, ${Math.round(win.part * 100)}%` : "Download"; onClicked: { if (win.part >= 0) { load.running = false; book.running = true; return; } win.news = win.trouble = ""; win.part = 0; load.command = ["setpriv", "--pdeathsig", "TERM", "python3", "-I", win.script, "get", ...win.picked.map(w => w.path)]; load.running = true; } },
        Btn { visible: win.page === 0; icon: "folder_open"; word: "Folder"; onClicked: Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1"; exec gio open "$1"', "sh", Wallpapers.folder]) }
    ]
    component Poster: Item {
        id: poster
        property url source
        property bool on: false
        property bool dim: false
        property bool film: false
        property bool pin: false
        property string name
        property string tag
        property string mark: "check"
        signal clicked()
        ClippingRectangle {
            id: frame
            anchors { fill: parent; margins: poster.on ? 10 : 6 } radius: poster.on ? 28 : 18; color: Theme.card
            Behavior on anchors.margins { Anim { type: Anim.FastSpatial } }
            Behavior on radius { Anim { type: Anim.FastSpatial } }
            Image { id: pic; anchors.fill: parent; source: poster.source; sourceSize: Qt.size(480, 270); fillMode: Image.PreserveAspectCrop; asynchronous: true; opacity: status === Image.Ready ? (poster.dim ? 0.45 : 1) : 0; scale: hover.containsMouse ? 1.05 : 1
                Behavior on opacity { Anim { type: Anim.Effects; duration: 400 } }
                Behavior on scale { Anim {} } }
            Rectangle { visible: poster.pin; anchors { left: parent.left; top: parent.top; margins: 10; leftMargin: poster.film ? 42 : 10 } width: 26; height: 26; radius: 13; color: Qt.alpha(Theme.base, 0.82); Icon { anchors.centerIn: parent; text: "push_pin"; size: 15; filled: true; color: Theme.accent } }
            Rectangle { visible: poster.film; anchors { left: parent.left; top: parent.top; margins: 10 } width: 26; height: 26; radius: 13; color: Qt.alpha(Theme.base, 0.82); Icon { anchors.centerIn: parent; text: "play_arrow"; size: 17; color: Theme.text } }
            Rectangle { anchors { left: parent.left; bottom: parent.bottom; margins: 10 } visible: poster.name !== ""; width: Math.min(nm.implicitWidth + 22, parent.width - 20); height: 26; radius: 13; color: Qt.alpha(Theme.base, 0.82); opacity: hover.containsMouse || poster.on || pic.status !== Image.Ready ? 1 : 0
                Behavior on opacity { Anim { type: Anim.Effects } }
                Label { id: nm; x: 11; width: parent.width - 22; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; font.pixelSize: Theme.px(12); text: poster.name + (poster.tag ? "  \u00b7  " + poster.tag : "") } }
        }
        Rectangle { anchors { fill: frame; margins: -4 } visible: poster.on; radius: 32; color: "transparent"; border { width: 3; color: Theme.accent } }
        Rectangle { visible: poster.on || poster.dim; anchors { right: frame.right; top: frame.top; margins: 10 } width: 30; height: 30; radius: 15; color: poster.dim ? Theme.card : Theme.accent; Icon { anchors.centerIn: parent; text: poster.mark; size: 18; color: poster.dim ? Theme.text : Theme.accentText } }
        MouseArea { id: hover; readonly property bool navStop: true; readonly property int navRadius: 22; function press() { clicked(null); } anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: poster.clicked() }
    }
    Component {
        id: mine
        GridView {
            id: g0
            clip: true; boundsBehavior: Flickable.StopAtBounds
            cellWidth: width / 3; cellHeight: cellWidth * 9 / 16
            model: Wallpapers.sorted(Array.from(Config.s.wallPins))
            delegate: Poster { required property string modelData; width: g0.cellWidth; height: g0.cellHeight; source: Wallpapers.url(Wallpapers.small(modelData)); film: Wallpapers.moves(modelData); pin: Wallpapers.pinned(modelData); on: modelData === Wallpapers.current; name: modelData.split("/").pop().replace(/\.\w+$/, ""); onClicked: Wallpapers.choose(modelData) }
            Column { visible: g0.count === 0; anchors.centerIn: parent; spacing: 14; Label { anchors.horizontalCenter: parent.horizontalCenter; text: "No pictures yet"; color: Theme.dim } Btn { main: true; icon: "travel_explore"; word: "Get some"; onClicked: win.page = 1 } }
        }
    }
    Component {
        id: style
        Flickable {
            id: sheet
            clip: true; boundsBehavior: Flickable.StopAtBounds; contentHeight: col.height
            readonly property real cell: (width - 24) / 3
            Column {
                id: col
                width: parent.width; spacing: 14
                Group {
                    width: parent.width
                    SetSlider { title: "Size"; note: "Small shows more of the picture, large more of the style"; key: "wallCell"; from: 8; to: 32; step: 2; show: v => v + " px" }
                    SetChoice { title: "Colors"; key: "wallInk"; options: [{ name: "Picture", value: "picture" }, { name: "Theme", value: "theme" }, { name: "One color", value: "mono" }] }
                    SetChoice { title: "Animation"; key: "wallMove"; options: [{ name: "Off", value: "none" }, { name: "Twinkle", value: "twinkle" }, { name: "Rain", value: "rain" }, { name: "Wave", value: "wave" }] }
                    SetSlider { visible: Config.s.wallMove !== "none"; title: "Speed"; note: Config.calm ? "Motion is reduced in the settings, so it stands still" : Config.s.wallBattery ? "Stands still behind a full screen and on battery" : "Stands still behind a full screen"; key: "wallPace"; from: 0.25; to: 2; step: 0.25; show: v => v + "x" }
                }
                Grid {
                    columns: 3; spacing: 12
                    Repeater {
                        model: [{ id: "", name: "As it is", note: "The picture itself" }, ...WallStyles.list]
                        Item {
                            id: card
                            required property var modelData
                            readonly property bool on: Config.s.wallStyle === modelData.id
                            width: sheet.cell; height: width * 9 / 16 + 46
                            ClippingRectangle {
                                id: view
                                width: parent.width; height: width * 9 / 16; radius: card.on ? 28 : 18; color: Theme.card
                                Behavior on radius { Anim { type: Anim.FastSpatial } }
                                // as on the screen, only smaller
                                Image {
                                    anchors.fill: parent; source: Wallpapers.url(Wallpapers.small(Wallpapers.current)); sourceSize.width: 640
                                    fillMode: Image.PreserveAspectCrop; asynchronous: true
                                    readonly property real unit: Math.max(7, Config.s.wallCell * 0.6)
                                    layer { enabled: card.modelData.id !== ""; smooth: true; textureSize: WallStyles.layerSize(card.modelData.id, unit, width, height); effect: StyledLayer { kind: card.modelData.id; unit: Math.max(7, Config.s.wallCell * 0.6) } }
                                }
                            }
                            Rectangle { anchors { fill: view; margins: -4 } visible: card.on; radius: 32; color: "transparent"; border { width: 3; color: Theme.accent } }
                            Label { id: called; anchors { top: view.bottom; topMargin: 8 } x: 6; text: card.modelData.name; bold: true; color: card.on ? Theme.accent : Theme.text }
                            Label { anchors.top: called.bottom; x: 6; width: parent.width - 12; elide: Text.ElideRight; text: card.modelData.note; color: Theme.dim; font.pixelSize: Theme.px(12) }
                            MouseArea { readonly property bool navStop: true; readonly property int navRadius: 22; function press() { clicked(null); } anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Config.s.wallStyle = card.modelData.id }
                        }
                    }
                }
                Item { width: 1; height: 4 }
            }
        }
    }
    Component {
        id: more
        Item {
            id: bankPage
            readonly property var rows: { const q = find.text.trim().toLowerCase(); return q === "" ? win.bank : win.bank.filter(w => w.name.toLowerCase().includes(q)); }
            Field { id: find; width: parent.width; implicitHeight: 42; radius: 21; color: Theme.card; hint: `Search ${win.bank.length || ""} wallpapers` }
            GridView {
                id: g1
                y: 52; width: parent.width; height: parent.height - y; clip: true; boundsBehavior: Flickable.StopAtBounds
                cellWidth: width / 3; cellHeight: cellWidth * 9 / 16; cacheBuffer: 0
                model: ScriptModel { values: bankPage.rows; objectProp: "path" }
                delegate: Poster {
                    id: cell
                    required property var modelData
                    readonly property string s: win.small[modelData.path] ?? ""
                    width: g1.cellWidth; height: g1.cellHeight
                    source: s && s !== "none" ? Files.url(s) : ""
                    on: !!win.chosen[modelData.path] && !modelData.have; dim: modelData.have; mark: modelData.have ? "download_done" : "check"
                    name: modelData.name; tag: modelData.have ? "Downloaded" : win.human(modelData.size)
                    Component.onCompleted: win.want(modelData.path)
                    onClicked: { if (modelData.have) { Wallpapers.choose(modelData.file); return; } const c = Object.assign({}, win.chosen); c[modelData.path] = !c[modelData.path]; win.chosen = c; }
                }
            }
            Label { anchors.centerIn: parent; visible: g1.count === 0; color: Theme.dim; text: book.running ? "Looking what is there" : win.trouble || "Nothing with that name" }
        }
    }
}
