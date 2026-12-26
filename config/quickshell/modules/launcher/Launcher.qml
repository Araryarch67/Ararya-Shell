import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io      // execDetached with options needs it
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services
import "calc.js" as Calc

// Daftar di atas, kolom cari di bawah. ">" lists commands, ":" emoji, "/" files; sums are worked out as you type.
// Transisi daftar mengikuti AppList di caelestia-shell (GPL-3.0).
FocusScope {
    id: root
    readonly property int row: 57
    readonly property int maxRows: 7
    readonly property bool commands: input.text.startsWith(">")
    readonly property bool deep: input.text.startsWith("/")          // only files
    readonly property string wanted: input.text.startsWith(">wallpaper ") ? "walls" : input.text.startsWith(">theme ") ? "themes" : input.text.startsWith(":") ? "emoji" : "list"
    property string mode: Shell.query.startsWith(">wallpaper ") ? "walls" : Shell.query.startsWith(">theme ") ? "themes" : Shell.query.startsWith(":") ? "emoji" : "list"
    readonly property bool walls: mode === "walls"
    readonly property bool themes: mode === "themes"
    readonly property var round: walls ? wallpapers : themes ? looks : null       // the carousel on screen
    readonly property bool faces: mode === "emoji"
    readonly property real listHeight: round ? 204 : faces ? emoji.implicitHeight : (list.count > 0 ? Math.min(list.count, maxRows) * row : 88)
    implicitWidth: round ? Math.max(720, round.implicitWidth) : 600
    implicitHeight: listHeight + 16 + field.height

    // ganti isi: pudar, tukar, muncul lagi; ukuran panel ikut beranimasi
    onWantedChanged: if (wanted !== mode) swap.restart()
    SequentialAnimation {
        id: swap
        ParallelAnimation {
            Anim { target: stage; property: "opacity"; to: 0; type: Anim.Effects }
            Anim { target: stage; property: "scale"; to: 0.94; type: Anim.Effects }
        }
        ScriptAction { script: root.mode = root.wanted }
        ParallelAnimation {
            Anim { target: stage; property: "opacity"; to: 1; type: Anim.Effects }
            Anim { target: stage; property: "scale"; to: 1 }
        }
    }
    Connections {
        target: Shell
        function onQueryChanged() { input.text = Shell.query; }
    }
    function pick(path) {
        if (!path) return;
        Shell.close();
        if (path !== Wallpapers.current) Wallpapers.choose(path);
    }

    function wear(theme) { if (!theme) return; looks.own = true; looks.take(); Shell.close(); }

    readonly property var actions: [
        { name: "Wallpaper", comment: "Change wallpaper and colors", glyph: "wallpaper", run: () => { input.text = ">wallpaper "; } },
        { name: "Theme", comment: "Change the colors of everything", glyph: "palette", run: () => { input.text = ">theme "; } },
        { name: "Dashboard", comment: "Calendar, media, and system", glyph: "dashboard", run: () => Shell.show("dashboard") },
        { name: "Sound", comment: "Volume, output, equalizer, and microphone", glyph: "volume_up", run: () => Shell.popout("audio") },
        { name: "Internet", comment: "Wi-Fi and Ethernet", glyph: "wifi", run: () => Shell.popout("network") },
        { name: "Bluetooth", comment: "Connect devices", glyph: "bluetooth", run: () => Shell.popout("bluetooth") },
        { name: "Battery", comment: "Power mode and brightness", glyph: "battery_full", run: () => Shell.popout("battery") },
        { name: "Displays", comment: "Duplicate, extend, or switch screens", glyph: "desktop_windows", run: () => Shell.show("displays") },
        { name: "Clipboard", comment: "What you copied before", glyph: "content_paste", run: () => Shell.show("clipboard") },
        { name: "Record", comment: "Record the screen or a part of it", glyph: "radio_button_checked", run: () => { Shell.close(); Shell.later(() => Shell.shot("record")); } },
        { name: "Copy text", comment: "Read text from the screen", glyph: "document_scanner", run: () => { Shell.close(); Shell.later(() => Shell.shot("text")); } },
        { name: "Pick color", comment: "Copy a color from the screen", glyph: "colorize", run: () => { Shell.close(); Shell.later(() => Shell.shot("color")); } },
        { name: "Night light", comment: "Warm colors for the evening", glyph: "bedtime", run: () => { Shell.close(); Night.toggle(); } },
        { name: "Store", comment: "Find, install and remove apps", glyph: "storefront", run: () => { Shell.close(); Shell.store = true; } },
        { name: "Updates", comment: "New versions and Arch news", glyph: "deployed_code_update", run: () => { Shell.close(); Shell.updatesPage = 0; Shell.updates = true; } },
        { name: "Restore", comment: "Go back to an earlier snapshot", glyph: "history", run: () => { Shell.close(); Shell.updatesPage = 1; Shell.updates = true; } },
        { name: "Monitor", comment: "What keeps the computer busy", glyph: "monitoring", run: () => { Shell.close(); Shell.monitoring = true; } },
        { name: "Assistant", comment: "Gemini finds what is wrong on this computer", glyph: "auto_awesome", run: () => { Shell.close(); Shell.assist = true; } },
        { name: "Dev", comment: "Web sites, databases and projects", glyph: "code", run: () => { Shell.close(); Shell.dev = true; } },
        { name: "Emulator", comment: "Windows or Linux in a machine", glyph: "stadia_controller", run: () => { Shell.close(); Shell.emulator = true; } },
        { name: "Welcome", comment: "The tour with Rara", glyph: "waving_hand", run: () => { Shell.close(); Shell.welcome = true; } },
        { name: "Settings", comment: "Fonts, bar, colors, and animations", glyph: "settings", run: () => { Shell.close(); Shell.settings = true; } },
        { name: "Shortcuts", comment: "List of all shortcuts", glyph: "keyboard", run: () => { Shell.close(); Shell.cheatsheet(); } },
        { name: "Lock screen", comment: "Lock this session", glyph: "lock", run: () => { Shell.close(); Quickshell.execDetached(["loginctl", "lock-session"]); } },
        { name: "Session", comment: "Log out, sleep, or power off", glyph: "power_settings_new", run: () => Shell.show("session") }
    ]

    // Files in your home folder, by name. Hidden and ignored ones are left out.
    readonly property string home: Quickshell.env("HOME")
    readonly property string asked: {
        const t = input.text.replace(/^\//, "").trim();
        return deep ? t.toLowerCase() : "";        // only when asked for with "/", so that Enter never opens a file by surprise
    }
    property var files: []
    property var known: ({})          // rows keep their identity while you type
    onAskedChanged: { if (asked === "") files = []; else pace.restart(); }
    Timer { id: pace; interval: 90; onTriggered: if (!find.running) find.look() }
    Process {
        id: find
        property string about: ""
        function look() {
            about = root.asked;
            if (about === "") return;
            const words = about.split(/\s+/).map(w => w.replace(/[.*+?^${}()|[\]\\]/g, "\\$&"));
            command = ["setpriv", "--pdeathsig", "TERM", "timeout", "4", "fd", "--ignore-case", "--one-file-system", "--type", "f", "--type", "d", "--max-results", "4000", "--color", "never", "--", words.join(".*"), root.home];
            running = true;
        }
        stdout: StdioCollector {
            id: found
            onStreamFinished: {
                if (find.about !== root.asked) return;
                const q = find.about, seen = {};
                root.files = text.split("\n").filter(p => p).map(p => {
                    const n = p.replace(/\/$/, "").split("/").pop().toLowerCase(), depth = p.split("/").length;
                    return { p, s: (n === q ? 100 : n.replace(/\.[^.]*$/, "") === q ? 95 : n.startsWith(q) ? 70 : n.split(/[\s\-_.]+/).some(w => w.startsWith(q)) ? 50 : 30) - depth * 3 - n.length / 20 };
                }).sort((a, b) => b.s - a.s || a.p.localeCompare(b.p)).slice(0, 40).map(f => seen[f.p] = root.known[f.p] ?? root.entry(f.p));
                root.known = seen;
            }
        }
        onExited: if (about !== root.asked) Qt.callLater(find.look)
    }
    function entry(path) {
        const folder = path.endsWith("/"), clean = path.replace(/\/$/, ""), cut = clean.lastIndexOf("/"), name = clean.slice(cut + 1);
        return { name, comment: clean.slice(0, cut).replace(home, "~"), glyph: Files.icon(name, folder), path: clean };
    }
    function reveal(path) {
        Shell.close();
        const uri = "file://" + path.split("/").map(encodeURIComponent).join("/");
        Quickshell.execDetached(["sh", "-c", 'gdbus call --session --dest org.freedesktop.FileManager1 --object-path /org/freedesktop/FileManager1 --method org.freedesktop.FileManager1.ShowItems "[\'$1\']" "" >/dev/null 2>&1 || xdg-open "$2"', "sh", uri.replace(/'/g, "%27"), path.slice(0, path.lastIndexOf("/")) || "/"]);
    }

    // sums, units and money
    readonly property var sum: {
        if (commands || deep || wanted !== "list") return null;
        const a = Calc.answer(input.text, Rates.list);
        if (a?.waits || a?.money) Qt.callLater(Rates.want);
        if (a?.waits) return Rates.failed ? { name: "No exchange rates", comment: "Could not reach the European Central Bank", glyph: "currency_exchange", run: () => Rates.want() } : { name: "Getting exchange rates", comment: "From the European Central Bank", glyph: "currency_exchange", run: () => {} };
        if (!a) return null;
        return { name: a.shown, comment: a.note + (a.money ? `, European Central Bank, ${new Date(Rates.day + "T12:00").toLocaleDateString(Qt.locale("en_US"), "d MMMM")}` : "") + ". Enter copies it", glyph: a.money ? "currency_exchange" : "calculate", big: true,
            run: () => { Shell.close(); Quickshell.execDetached(["wl-copy", "--", a.copy]); } };
    }
    readonly property var stages: Stages.list.map(s => ({ name: s.name, comment: "Stage: open these windows again", glyph: "view_quilt", run: () => { Shell.close(); Stages.run("open", s.name); } }))

    function score(e, q) {
        const n = e.name.toLowerCase();
        if (n === q) return 100;
        if (n.startsWith(q)) return 80;
        if (n.split(/[\s\-_]+/).some(w => w.startsWith(q))) return 60;
        if (n.includes(q)) return 40;
        const extra = [e.genericName, e.id, ...(e.keywords ?? [])].join(" ").toLowerCase();
        return extra.includes(q) ? 20 : 0;
    }
    function launch(e) {
        if (!e) return;
        if (e.run) { e.run(); return; }
        if (e.path) { Shell.close(); Quickshell.execDetached({ command: ["xdg-open", e.path], environment: { MALLOC_CONF: null } }); return; }
        Shell.close();
        if (e.runInTerminal)
            Quickshell.execDetached({ command: DefaultApps.terminal(e.command), workingDirectory: e.workingDirectory, environment: { MALLOC_CONF: null } });
        else
            // Java ignores the X11 size and only takes whole numbers
            Quickshell.execDetached({ command: Sys.onCard([...e.command]), workingDirectory: e.workingDirectory,
                environment: { MALLOC_CONF: null, J2D_UISCALE: String(Math.max(1, Math.round(Hyprland.focusedMonitor?.scale ?? 1))) } });
    }

    Item {
    id: stage
    anchors { left: parent.left; right: parent.right; bottom: field.top; bottomMargin: 16 }
    height: root.listHeight
    WallpaperList {
        id: wallpapers
        anchors { top: parent.top; bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
        width: implicitWidth
        visible: root.walls
        filter: root.walls ? input.text.slice(11).trim().toLowerCase() : ""
        onPicked: path => root.pick(path)
    }
    ThemeList {
        id: looks
        anchors { top: parent.top; bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
        width: implicitWidth
        visible: root.themes
        filter: root.themes ? input.text.slice(7).trim().toLowerCase() : ""
        onPicked: theme => root.wear(theme)
    }
    EmojiGrid {
        id: emoji
        anchors.fill: parent
        visible: root.faces
        filter: root.faces ? input.text.slice(1).trim().toLowerCase() : ""
    }
    ListView {
        id: list
        property bool moved: false      // you chose a row, so late results leave it alone
        property bool fresh: true       // rows follow each other only when the launcher opens
        Timer { running: true; interval: 350; onTriggered: list.fresh = false }
        visible: root.mode === "list"
        anchors.fill: parent
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        preferredHighlightBegin: 0
        preferredHighlightEnd: height
        highlightRangeMode: ListView.ApplyRange
        highlightFollowsCurrentItem: false
        highlight: Rectangle {
            y: list.currentItem?.y ?? 0
            width: list.width
            height: root.row
            radius: 16
            color: Qt.alpha(Theme.text, 0.08)
            Behavior on y { Anim {} }
        }
        model: ScriptModel {
            onValuesChanged: Qt.callLater(() => { if (list && !list.moved) list.currentIndex = 0; })
            values: {
                const q = input.text.trim().toLowerCase();
                if (root.commands) {
                    const c = q.slice(1).trim();
                    return root.actions.filter(a => a.name.toLowerCase().includes(c));
                }
                const all = [...DesktopEntries.applications.values];
                const byName = (a, b) => a.name.localeCompare(b.name);
                if (q === "") return all.sort(byName);
                if (root.deep) return root.files;
                // apps first, then what the shell itself can do
                const more = [...root.actions, ...root.stages].map(e => ({ e, s: root.score(e, q) - 15 })).filter(x => x.s >= 45);
                const best = all.map(e => ({ e, s: root.score(e, q) })).filter(x => x.s > 0).concat(more)
                    .sort((a, b) => b.s - a.s || byName(a.e, b.e)).map(x => x.e);
                return [...(root.sum ? [root.sum] : []), ...best];
            }
        }
        remove: Transition { Anim { property: "opacity"; to: 0; type: Anim.Effects } }
        move: Transition {
            Anim { property: "y" }
        }
        displaced: Transition {
            Anim { property: "y" }
        }
        delegate: Item {
            id: item
            Enter { of: item; order: list.fresh ? item.index : 0; dy: list.fresh ? 40 : 12; zoom: list.fresh ? 0.94 : 0.98 }
            required property var modelData
            required property int index
            width: list.width
            height: root.row
            IconImage {
                id: ico
                anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                visible: !item.modelData.glyph
                implicitSize: 33
                scale: item.ListView.isCurrentItem ? 1.15 : 1
                Behavior on scale { Anim { type: Anim.FastSpatial } }
                source: visible ? Quickshell.iconPath(item.modelData.icon, "application-x-executable") : ""
            }
            Icon {
                anchors.centerIn: ico
                visible: !!item.modelData.glyph
                text: item.modelData.glyph ?? ""
                color: Theme.accent
                size: 24
                scale: item.ListView.isCurrentItem ? 1.15 : 1
                Behavior on scale { Anim { type: Anim.FastSpatial } }
            }
            Column {
                anchors { left: ico.right; leftMargin: 12; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                Label { width: parent.width; elide: Text.ElideRight; text: item.modelData.name; font.pixelSize: Theme.px(item.modelData.big ? 19 : 14) }
                Label {
                    width: parent.width; elide: Text.ElideRight
                    visible: text !== ""
                    text: item.modelData.comment || item.modelData.genericName || ""
                    color: Theme.dim
                    font.pixelSize: Theme.px(12)
                }
            }
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPositionChanged: { list.currentIndex = item.index; list.moved = true; }
                onClicked: ev => item.modelData.path && ev.modifiers & Qt.ControlModifier ? root.reveal(item.modelData.path) : root.launch(item.modelData)
            }
        }
    }
    Row {
        anchors.centerIn: parent
        spacing: 12
        readonly property bool empty: root.round ? root.round.count === 0 : root.faces ? emoji.count === 0 : list.count === 0
        opacity: empty ? 1 : 0
        scale: empty ? 1 : 0.5
        Behavior on opacity { Anim { type: Anim.Effects } }
        Behavior on scale { Anim {} }
        Icon { anchors.verticalCenter: parent.verticalCenter; text: "search"; size: 36; color: Theme.variant }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            Label { text: root.themes ? "No such theme" : root.walls ? "No wallpapers" : root.deep && input.text.length < 2 ? "Search your files" : "No results"; color: Theme.variant; font { pixelSize: Theme.px(16) } }
            Label { text: root.themes ? "Try another word" : root.walls ? "Add images to ~/Pictures/Wallpapers" : root.deep && input.text.length < 2 ? "Type a part of the name" : root.commands || root.deep ? "Try another word" : "Enter looks in Ararya Store, / in front in your files"; color: Theme.dim }
        }
    }
    }

    Item {
        id: field
        anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
        height: 46
        Rectangle { anchors.fill: parent; radius: height / 2; color: Theme.card }
        Icon {
            id: glass
            anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
            text: root.commands ? "terminal" : root.wanted === "emoji" ? "mood" : root.deep ? "folder_open" : root.sum ? "calculate" : "search"
            color: Theme.accent
            size: 20
        }
        Label {
            anchors { left: glass.right; leftMargin: 14; verticalCenter: glass.verticalCenter }
            opacity: input.text === "" ? 1 : 0
            Behavior on opacity { Anim { type: Anim.Effects } }
            text: "Apps and sums.  > commands   : emoji   / files"
            color: Theme.dim
            font.pixelSize: Theme.px(14)
        }
        TextInput {
            id: input
            anchors { left: glass.right; leftMargin: 14; right: parent.right; rightMargin: 16; verticalCenter: glass.verticalCenter }
            focus: true
            clip: true
            onTextChanged: list.moved = false
            Component.onCompleted: text = Shell.query
            color: Theme.text
            selectionColor: Theme.accent
            selectedTextColor: Theme.accentText
            font { family: Theme.textFont; pixelSize: Theme.px(14); weight: Font.Medium; variableAxes: ({ wght: 500 }) }
            Keys.onPressed: ev => {
                if (root.round) {
                    if (root.walls && ev.key === Qt.Key_P && ev.modifiers & Qt.ControlModifier) wallpapers.turn(wallpapers.currentIndex);
                    else if (ev.key === Qt.Key_Right || ev.key === Qt.Key_Down || ev.key === Qt.Key_Tab) root.round.step(1);
                    else if (ev.key === Qt.Key_Left || ev.key === Qt.Key_Up || ev.key === Qt.Key_Backtab) root.round.step(-1);
                    else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) { if (root.themes) root.wear(looks.currentItem?.modelData); else root.pick(wallpapers.currentItem?.modelData); }
                    else return;
                    ev.accepted = true;
                    return;
                }
                const ctrl = ev.modifiers & Qt.ControlModifier;
                if (root.faces) {
                    if (ev.key === Qt.Key_Right || ev.key === Qt.Key_Tab) emoji.step(1);
                    else if (ev.key === Qt.Key_Left || ev.key === Qt.Key_Backtab) emoji.step(-1);
                    else if (ev.key === Qt.Key_Down) emoji.step(emoji.columns);
                    else if (ev.key === Qt.Key_Up) emoji.step(-emoji.columns);
                    else if (ev.key === Qt.Key_PageDown) emoji.step(emoji.columns * 5);
                    else if (ev.key === Qt.Key_PageUp) emoji.step(-emoji.columns * 5);
                    else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) emoji.take(!(ev.modifiers & Qt.ShiftModifier));
                    else return;
                    ev.accepted = true;
                    return;
                }
                const row = list.currentItem?.modelData;
                if (ctrl && row?.path && (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter)) { root.reveal(row.path); ev.accepted = true; return; }
                if (ev.key === Qt.Key_Down || ev.key === Qt.Key_Tab || (ctrl && ev.key === Qt.Key_N)) { list.moved = true; list.incrementCurrentIndex(); }
                else if (ev.key === Qt.Key_Up || ev.key === Qt.Key_Backtab || (ctrl && ev.key === Qt.Key_P)) { list.moved = true; list.decrementCurrentIndex(); }
                else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) { if (list.count === 0 && !root.commands && !root.deep && input.text.trim().length > 1) { const q = input.text.trim(); Shell.close(); Shell.shop(q); } else root.launch(list.currentItem?.modelData); }
                else return;
                ev.accepted = true;
            }
        }
    }
}
