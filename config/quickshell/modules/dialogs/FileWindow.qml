import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.config
import qs.components
import qs.modules.settings
import qs.services

// For apps (Dialogs.qml) and for our own windows (FileDialog.qml): choose files or a folder, or say where to save. Type to search; a path that starts with / or ~ is opened.
FloatingWindow {
    id: win
    property var q: ({})
    signal answer(var a)
    readonly property bool save: q.save === true
    readonly property bool folders: q.folders === true
    readonly property string home: Quickshell.env("HOME")
    property string here: ""
    property var items: []
    property bool lately: false           // the list of recent files
    property bool writable: true
    property string problem: ""
    property var picked: []               // paths
    property string aim: ""               // a folder that is marked; Enter goes in
    property string mark: ""              // where a range starts
    property int filter: q.filter ?? 0
    property bool sure: false             // replacing a file has been confirmed
    property bool naming: false           // a new folder is being named
    title: q.title || (save ? "Save a file" : folders ? "Choose a folder" : q.many ? "Open files" : "Open a file")
    color: Theme.base
    property size fit: Shell.room(1040, 690)
    implicitWidth: fit.width; implicitHeight: fit.height
    minimumSize: fit; maximumSize: fit
    onClosed: answer(null)

    readonly property var match: {
        const g = q.filters?.[filter]?.globs ?? [];
        if (!g.length || g.includes("*")) return null;
        const one = p => p.replace(/[.+^${}()|\\]/g, "\\$&").replace(/\*/g, ".*").replace(/\?/g, ".");
        try { return new RegExp("^(?:" + g.map(one).join("|") + ")$", "i"); } catch (e) { return null; }
    }
    // "file 2" before "file 10"
    function order(a, b) {
        const x = a.toLowerCase().match(/\d+|\D+/g) ?? [], y = b.toLowerCase().match(/\d+|\D+/g) ?? [];
        for (let i = 0; i < Math.min(x.length, y.length); i++) {
            const c = /^\d/.test(x[i]) && /^\d/.test(y[i]) ? Number(x[i]) - Number(y[i]) : x[i].localeCompare(y[i]);
            if (c) return c;
        }
        return x.length - y.length;
    }
    readonly property var shown: {
        const t = find.text.trim().toLowerCase(), path = /^[\/~]/.test(t), by = Config.s.pickSort;
        const l = items.filter(i => (Config.s.pickHidden || !i[4]) && (path || i[0].toLowerCase().includes(t)) && (i[1] === "d" || !folders && (!match || match.test(i[0]))));
        if (lately) return l;
        return l.map((i, n) => [i, n]).sort(([a, x], [b, y]) => (b[1] === "d") - (a[1] === "d") || (by === "date" ? b[3] - a[3] : by === "size" ? b[2] - a[2] : 0) || order(a[0], b[0]) || x - y).map(p => p[0]);
    }
    // the name it gets, with the ending the asking window wants
    readonly property string called: { const n = name.text.trim(); return n && q.suffix && !n.includes(".") ? n + "." + q.suffix : n; }
    readonly property bool taken: save && called !== "" && items.some(i => i[0] === called)
    readonly property bool ready: save ? name.text.trim() !== "" && !/^\.{1,2}$|\//.test(name.text.trim()) && !lately && writable : folders ? here !== "" : picked.length > 0 || aim !== ""

    Component.onCompleted: {
        name.text = q.name ?? "";
        const places = q.places ?? [];
        open(q.folder || (places.find(p => p.name === "Downloads") ?? places[0])?.path || home);
        Qt.callLater(() => { if (save) { name.forceActiveFocus(); const i = name.text.lastIndexOf("."); name.select(0, i > 0 ? i : name.text.length); } else keys.forceActiveFocus(); });
    }
    function look(what, path) { ls.command = ["python3", "-I", Quickshell.shellPath("scripts/files.py"), what, path]; ls.running = false; ls.running = true; }
    function open(path) { find.text = ""; naming = false; look("list", path); }
    function up() { if (lately) open(home); else if (here !== "/") open(here.slice(0, here.lastIndexOf("/")) || "/"); }
    function recent() { ls.running = false; lately = true; here = ""; items = q.recent; picked = []; problem = ""; find.text = ""; view.item?.positionViewAtBeginning(); }
    Process {
        id: ls
        stdout: StdioCollector {
            onStreamFinished: {
                let d;
                try { d = JSON.parse(text); } catch (e) { return; }
                win.problem = d.error;
                if (d.error && win.here !== "" && d.path !== win.here) { win.sure = false; return; }     // stay where we are
                win.lately = false; win.here = d.path; win.items = d.items; win.writable = d.write ?? false; win.picked = []; win.aim = ""; win.mark = ""; win.sure = false;
                view.item?.positionViewAtBeginning();
                if (nav.on && !win.save) Qt.callLater(() => nav.go(nav.stops().find(s => s.it.entry)));
            }
        }
    }
    function touch(i, ev) {
        const path = i[5], dir = i[1] === "d";
        aim = dir && !folders ? path : "";
        if (save && !dir) { name.text = i[0]; sure = false; return; }
        const many = q.many && !(dir && !folders);
        if (many && ev && ev.modifiers & Qt.ShiftModifier && mark) {
            const l = shown.map(x => x[5]), a = l.indexOf(mark), b = l.indexOf(path);
            picked = l.slice(Math.min(a, b), Math.max(a, b) + 1).filter(p => folders || shown.find(x => x[5] === p)[1] !== "d");
        } else if (many && ev && ev.modifiers & Qt.ControlModifier) { picked = picked.includes(path) ? picked.filter(p => p !== path) : picked.concat([path]); mark = path; }
        else { picked = dir && !folders ? [] : [path]; mark = path; }
    }
    function enter(i) { if (i[1] === "d") open(i[5]); else if (save) { name.text = i[0]; accept(); } else { if (!picked.includes(i[5])) picked = [i[5]]; accept(); } }
    function accept() {
        if (aim && !(save && name.activeFocus)) { open(aim); return; }
        if (!ready) return;
        if (taken && !sure) { sure = true; return; }
        const files = save ? [(here === "/" ? "" : here) + "/" + called] : folders && !picked.length ? [here] : picked;
        answer({ files, filter, choices: extra.answer });
    }

    FocusScope {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onReleased: ev => nav.release(ev)
        Keys.onPressed: ev => {
            const ctrl = ev.modifiers & Qt.ControlModifier, at = nav.current();
            if (ev.key === Qt.Key_Escape) { if (find.text !== "") { find.text = ""; keys.forceActiveFocus(); } else win.answer(null); }
            else if (ev.key === Qt.Key_Space && at?.entry && win.q.many) win.touch(at.entry, { modifiers: Qt.ControlModifier });
            else if (ctrl && ev.key === Qt.Key_H) Config.s.pickHidden = !Config.s.pickHidden;
            else if (ctrl && ev.key === Qt.Key_F) find.take();
            else if (ctrl && ev.key === Qt.Key_A && win.q.many) win.picked = win.shown.filter(i => win.folders || i[1] !== "d").map(i => i[5]);
            else if (ev.key === Qt.Key_Backspace || ev.modifiers & Qt.AltModifier && ev.key === Qt.Key_Up) win.up();
            else if (nav.press(ev)) return;
            else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) win.accept();
            else if (!ctrl && ev.text.length === 1 && ev.text > " " && !(ev.modifiers & Qt.AltModifier)) { find.take(); find.text = ev.text; }
            else return;
            ev.accepted = true;
        }

        // places
        Row {
            x: 24; y: 24; spacing: 12
            Icon { anchors.verticalCenter: parent.verticalCenter; text: win.save ? "save" : win.folders ? "folder_open" : "file_open"; filled: true; size: 24; color: Theme.accent }
            Label { anchors.verticalCenter: parent.verticalCenter; width: 150; elide: Text.ElideRight; bold: true; font.pixelSize: Theme.px(17); text: win.save ? "Save" : win.folders ? "Folder" : "Open" }
        }
        ListView {
            id: side
            x: 14; y: 72; width: 196; height: parent.height - y - 20; clip: true; boundsBehavior: Flickable.StopAtBounds; spacing: 3
            model: (win.q.recent?.length ? [{ name: "Recent", icon: "schedule", path: "", group: 0 }] : []).concat(win.q.places ?? [])
            delegate: Item {
                id: spot
                required property var modelData
                required property int index
                readonly property bool on: modelData.path === "" ? win.lately : win.here === modelData.path
                readonly property bool first: index > 0 && side.model[index - 1].group !== modelData.group
                width: 196; height: first ? 57 : 42
                Rectangle { visible: spot.first; x: 14; y: 7; width: parent.width - 28; height: 1; color: Theme.line }
                Rectangle {
                    id: pill
                    Enter { of: pill; order: spot.index; dx: -30; dy: 0; zoom: 1 }
                    anchors.bottom: parent.bottom
                    width: parent.width; height: 42; radius: 21
                    color: spot.on ? Theme.selected : "transparent"
                    Behavior on color { CAnim {} }
                    Icon { x: 16; anchors.verticalCenter: parent.verticalCenter; text: spot.modelData.icon; size: 20; filled: spot.on; color: spot.on ? Theme.selectedText : Theme.variant }
                    Label { x: 48; width: parent.width - 62; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; text: spot.modelData.name; bold: spot.on; font.pixelSize: Theme.px(14); color: spot.on ? Theme.selectedText : Theme.variant }
                    StateLayer { onClicked: if (spot.modelData.path === "") win.recent(); else win.open(spot.modelData.path) }
                }
            }
        }

        // title, search and view
        Column {
            x: 236; y: 18; width: parent.width - 640
            Label { width: parent.width; elide: Text.ElideRight; bold: true; font.pixelSize: Theme.px(21); text: win.title }
            Label { width: parent.width; elide: Text.ElideRight; color: Theme.dim; font.pixelSize: Theme.px(12); text: win.q.app ? "For " + win.q.app : "An app asks for this" }
        }
        Row {
            anchors { right: parent.right; rightMargin: 24 } y: 22; spacing: 6
            Field {
                id: find
                width: 230; implicitHeight: 40; radius: 20; color: Theme.card; hint: "Search, or type a path"
                Keys.onReturnPressed: {
                    const t = text.trim();
                    if (/^[\/~]/.test(t)) win.open(t.replace(/^~/, win.home));
                    else if (win.shown.length) win.enter(win.shown[0]);
                }
            }
            component Tool: Rectangle {
                id: tool
                property string icon
                property bool on: false
                signal used()
                width: 40; height: 40; radius: on ? 14 : 20; color: on ? Theme.selected : Theme.card
                Behavior on radius { Anim { type: Anim.FastSpatial } }
                Icon { anchors.centerIn: parent; text: tool.icon; size: 20; color: tool.on ? Theme.selectedText : Theme.variant }
                StateLayer { onClicked: tool.used() }
            }
            Tool { icon: Config.s.pickSort === "name" ? "sort_by_alpha" : Config.s.pickSort === "date" ? "calendar_today" : "straighten"; onUsed: Config.s.pickSort = ({ name: "date", date: "size", size: "name" })[Config.s.pickSort] ?? "name" }
            Tool { icon: Config.s.pickHidden ? "visibility" : "visibility_off"; on: Config.s.pickHidden; onUsed: Config.s.pickHidden = !Config.s.pickHidden }
            Tool { icon: Config.s.pickGrid ? "view_list" : "grid_view"; onUsed: Config.s.pickGrid = !Config.s.pickGrid }
        }

        // where we are
        Row {
            id: trail
            x: 236; y: 76; spacing: 6; height: 34
            Tool { width: 34; height: 34; icon: "arrow_upward"; onUsed: win.up() }
            Repeater {
                model: {
                    if (win.lately) return [{ name: "Recent files", path: "" }];
                    const inside = win.here === win.home || win.here.startsWith(win.home + "/");
                    const parts = (inside ? win.here.slice(win.home.length) : win.here).split("/").filter(p => p);
                    let at = inside ? win.home : "";
                    const all = [{ name: inside ? "Home" : "Computer", path: inside ? win.home : "/" }].concat(parts.map(p => ({ name: p, path: at += "/" + p })));
                    return all.length > 4 ? [all[0], { name: "…", path: all[all.length - 4].path }].concat(all.slice(-3)) : all;
                }
                Rectangle {
                    id: crumb
                    required property var modelData
                    required property int index
                    width: Math.min(190, cw.implicitWidth + 26); height: 34; radius: 17; color: Theme.card
                    Label { id: cw; anchors.centerIn: parent; width: Math.min(implicitWidth, 164); elide: Text.ElideMiddle; text: crumb.modelData.name; color: crumb.modelData.path === win.here ? Theme.text : Theme.variant }
                    StateLayer { onClicked: if (crumb.modelData.path) win.open(crumb.modelData.path) }
                }
            }
        }
        Row {
            anchors { right: parent.right; rightMargin: 24 } y: 76; spacing: 6
            visible: (win.save || win.folders) && !win.lately && win.writable
            Field {
                id: fresh
                visible: win.naming; width: 190; color: Theme.card; hint: "Name of the folder"
                Keys.onReturnPressed: { const n = text.trim(); if (n && !n.includes("/")) { win.look("mkdir", win.here + "/" + n); win.naming = false; keys.forceActiveFocus(); } }
            }
            Btn { icon: win.naming ? "close" : "create_new_folder"; word: win.naming ? "" : "New folder"; color: Theme.card; onClicked: { win.naming = !win.naming; if (win.naming) { fresh.text = ""; fresh.take(); } } }
        }

        // what is there
        Rectangle {
            id: area
            x: 230; y: 122; width: parent.width - x - 20; height: foot.y - y - 12; radius: 26; color: Theme.card
            Loader {
                id: view
                anchors { fill: parent; margins: 10 }
                sourceComponent: Config.s.pickGrid ? tiles : rows
            }
            Column {
                anchors.centerIn: parent; spacing: 8; visible: win.shown.length === 0
                Icon { anchors.horizontalCenter: parent.horizontalCenter; text: win.problem ? "lock" : "folder_off"; size: 42; color: Theme.variant }
                Label { anchors.horizontalCenter: parent.horizontalCenter; color: Theme.dim; text: win.problem || (find.text ? "Nothing with that name" : win.items.length ? "Nothing here that fits" : "Empty") }
            }
        }
        // the picture of a file, or a sign for it
        component Face: Item {
            id: face
            property var item
            property int glyph: 40
            readonly property bool pic: item[1] !== "d" && Files.icon(item[0], false) === "image" && item[2] < 60e6
            Icon { anchors.centerIn: parent; visible: img.status !== Image.Ready; text: Files.icon(face.item[0], face.item[1] === "d"); filled: true; size: face.glyph; color: face.item[1] === "d" ? Theme.accent : Theme.variant }
            ClippingRectangle {
                anchors.fill: parent; radius: Math.min(14, height / 4); color: "transparent"; visible: img.status === Image.Ready
                Image { id: img; anchors.fill: parent; asynchronous: true; cache: false; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(256, 256); source: face.pic ? Files.url(face.item[5]) : face.item[6] ? Files.url(face.item[6]) : "" }
            }
        }
        component Entry: Rectangle {
            id: entry
            property var item
            readonly property bool on: win.picked.includes(item[5]) || win.aim === item[5] || win.save && item[1] !== "d" && item[0] === name.text
            color: on ? Theme.selected : "transparent"
            Behavior on color { CAnim {} }
        }
        component Touch: StateLayer {
            property var entry
            onClicked: ev => { if (ev) { win.touch(entry, ev); keys.forceActiveFocus(); } else win.enter(entry); }
            onDoubleClicked: win.enter(entry)
        }
        Component {
            id: tiles
            GridView {
                id: grid
                cellWidth: Math.floor(width / 6); cellHeight: 132; clip: true; boundsBehavior: Flickable.StopAtBounds; cacheBuffer: 300
                model: win.shown
                delegate: Entry {
                    id: tile
                    required property var modelData
                    item: modelData
                    width: grid.cellWidth - 6; height: grid.cellHeight - 6; radius: on ? 28 : 18
                    Behavior on radius { Anim { type: Anim.FastSpatial } }
                    Face { x: 10; y: 10; width: parent.width - 20; height: 76; item: tile.item; glyph: 50 }
                    Label { x: 8; y: 90; width: parent.width - 16; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WrapAnywhere; maximumLineCount: 2; elide: Text.ElideRight; text: tile.item[0]; font.pixelSize: Theme.px(12); lineHeight: 0.9; color: tile.on ? Theme.selectedText : Theme.text }
                    Touch { entry: tile.item }
                }
            }
        }
        Component {
            id: rows
            ListView {
                clip: true; boundsBehavior: Flickable.StopAtBounds; spacing: 2
                model: win.shown
                delegate: Entry {
                    id: line
                    required property var modelData
                    item: modelData
                    width: ListView.view?.width ?? 0; height: 46; radius: on ? 23 : 14
                    Behavior on radius { Anim { type: Anim.FastSpatial } }
                    Face { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 34; height: 34; item: line.item; glyph: 24 }
                    Label { anchors { left: parent.left; leftMargin: 56; right: big.left; rightMargin: 12; verticalCenter: parent.verticalCenter } elide: Text.ElideMiddle; text: line.item[0]; color: line.on ? Theme.selectedText : Theme.text }
                    Label { id: big; anchors { right: parent.right; rightMargin: 112; verticalCenter: parent.verticalCenter } width: 70; horizontalAlignment: Text.AlignRight; color: Theme.dim; font.pixelSize: Theme.px(12); text: line.item[1] === "d" ? "" : Files.size(line.item[2]) }
                    Label { anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } color: Theme.dim; font.pixelSize: Theme.px(12); text: Files.when(line.item[3]) }
                    Touch { entry: line.item }
                }
            }
        }

        // name, kinds and buttons
        Column {
            id: foot
            x: 236; width: parent.width - x - 24; y: parent.height - implicitHeight - 20; spacing: 12
            Choices { id: extra; visible: list.length > 0; width: parent.width; list: win.q.choices ?? [] }
            Rectangle {
                visible: win.save
                width: parent.width; height: 48; radius: 24; color: Theme.card
                border { width: 2; color: win.taken ? Theme.critical : name.activeFocus ? Theme.accent : "transparent" }
                Icon { x: 18; anchors.verticalCenter: parent.verticalCenter; text: Files.icon(name.text, false); size: 20; color: Theme.accent }
                TextInput {
                    id: name
                    readonly property bool navStop: true
                    x: 50; width: parent.width - 70 - (note.visible ? note.width + 12 : 0); anchors.verticalCenter: parent.verticalCenter; clip: true; selectByMouse: true
                    color: Theme.text; selectionColor: Theme.accent; selectedTextColor: Theme.accentText
                    font { family: Theme.textFont; pixelSize: Theme.px(14); weight: Font.Medium; variableAxes: ({ wght: 500 }) }
                    onTextEdited: { win.sure = false; win.aim = ""; }
                    Keys.onReturnPressed: win.accept()
                }
                Label { id: note; visible: win.taken || !win.writable; anchors { right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter } text: win.writable ? "Already there" : "You cannot save in this folder"; color: Theme.critical }
            }
            Item {
                width: parent.width; height: 42
                Flickable {
                    anchors { left: parent.left; right: act.left; rightMargin: 14; verticalCenter: parent.verticalCenter } height: 32; contentWidth: kinds.implicitWidth; clip: true; flickableDirection: Flickable.HorizontalFlick; boundsBehavior: Flickable.StopAtBounds
                    Row {
                        id: kinds
                        spacing: 6; visible: (win.q.filters?.length ?? 0) > 1
                        Repeater {
                            model: win.q.filters ?? []
                            Btn { required property var modelData; required property int index; implicitHeight: 32; radius: 16; word: modelData.name.replace(/\s*\(\*?\..*\)$/, ""); main: win.filter === index; color: main ? Theme.accent : Theme.card; onClicked: { win.filter = index; win.picked = []; } }
                        }
                    }
                }
                Row {
                    id: act
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: 10
                    Btn { implicitHeight: 42; radius: 21; color: Theme.card; word: "Cancel"; onClicked: win.answer(null) }
                    Btn {
                        implicitHeight: 42; radius: 21; main: true; danger: win.sure && win.taken
                        enabled: win.ready; opacity: enabled ? 1 : 0.4
                        icon: win.save ? "save" : "check"
                        word: win.aim ? "Open folder" : win.sure && win.taken ? "Replace it" : (win.q.yes || (win.save ? "Save" : win.folders ? "Choose" : "Open")) + (win.picked.length > 1 ? " " + win.picked.length : "")
                        onClicked: win.accept()
                    }
                }
            }
        }
        Navigator { id: nav }
    }
}
