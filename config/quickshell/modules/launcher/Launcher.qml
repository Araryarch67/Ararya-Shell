import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io      // execDetached with options needs it
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services

// Daftar di atas, kolom cari di bawah. Ketik ">" untuk perintah shell.
// Transisi daftar mengikuti AppList di caelestia-shell (GPL-3.0).
FocusScope {
    id: root
    readonly property int row: 57
    readonly property int maxRows: 7
    readonly property bool commands: input.text.startsWith(">")
    readonly property bool wallWanted: input.text.startsWith(">wallpaper ")
    property bool walls: Shell.query.startsWith(">wallpaper ")
    readonly property real listHeight: walls ? 204 : (list.count > 0 ? Math.min(list.count, maxRows) * row : 88)
    implicitWidth: walls ? Math.max(720, wallpapers.implicitWidth) : 600
    implicitHeight: listHeight + 16 + field.height

    // ganti isi: pudar, tukar, muncul lagi; ukuran panel ikut beranimasi
    onWallWantedChanged: if (wallWanted !== walls) swap.restart()
    SequentialAnimation {
        id: swap
        ParallelAnimation {
            Anim { target: stage; property: "opacity"; to: 0; type: Anim.Effects }
            Anim { target: stage; property: "scale"; to: 0.94; type: Anim.Effects }
        }
        ScriptAction { script: root.walls = root.wallWanted }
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
        Wallpapers.apply(path);
    }

    readonly property var actions: [
        { name: "Wallpaper", comment: "Change wallpaper and colors", glyph: "wallpaper", run: () => { input.text = ">wallpaper "; } },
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
        { name: "Updates", comment: "New versions and Arch news", glyph: "deployed_code_update", run: () => { Shell.close(); Shell.updatesPage = 0; Shell.updates = true; } },
        { name: "Restore", comment: "Go back to an earlier snapshot", glyph: "history", run: () => { Shell.close(); Shell.updatesPage = 1; Shell.updates = true; } },
        { name: "Monitor", comment: "What keeps the computer busy", glyph: "monitoring", run: () => { Shell.close(); Shell.monitoring = true; } },
        { name: "Dev", comment: "Servers and projects", glyph: "code", run: () => { Shell.close(); Shell.dev = true; } },
        { name: "Emulator", comment: "Windows or Linux in a machine", glyph: "stadia_controller", run: () => { Shell.close(); Shell.emulator = true; } },
        { name: "Welcome", comment: "The tour with Rara", glyph: "waving_hand", run: () => { Shell.close(); Shell.welcome = true; } },
        { name: "Settings", comment: "Fonts, bar, colors, and animations", glyph: "settings", run: () => { Shell.close(); Shell.settings = true; } },
        { name: "Shortcuts", comment: "List of all shortcuts", glyph: "keyboard", run: () => { Shell.close(); Shell.cheatsheet(); } },
        { name: "Lock screen", comment: "Lock this session", glyph: "lock", run: () => { Shell.close(); Quickshell.execDetached(["loginctl", "lock-session"]); } },
        { name: "Session", comment: "Log out, sleep, or power off", glyph: "power_settings_new", run: () => Shell.show("session") }
    ]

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
        Shell.close();
        if (e.runInTerminal)
            Quickshell.execDetached({ command: DefaultApps.terminal(e.command), workingDirectory: e.workingDirectory });
        else
            // Java ignores the X11 size and only takes whole numbers
            Quickshell.execDetached({ command: e.command, workingDirectory: e.workingDirectory,
                environment: { J2D_UISCALE: String(Math.max(1, Math.round(Hyprland.focusedMonitor?.scale ?? 1))) } });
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
    ListView {
        id: list
        property bool fresh: true       // rows follow each other only when the launcher opens
        Timer { running: true; interval: 350; onTriggered: list.fresh = false }
        visible: !root.walls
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
            onValuesChanged: Qt.callLater(() => { if (list) list.currentIndex = 0; })
            values: {
                const q = input.text.trim().toLowerCase();
                if (root.commands) {
                    const c = q.slice(1).trim();
                    return root.actions.filter(a => a.name.toLowerCase().includes(c));
                }
                const all = [...DesktopEntries.applications.values];
                const byName = (a, b) => a.name.localeCompare(b.name);
                if (q === "") return all.sort(byName);
                return all.map(e => ({ e, s: root.score(e, q) })).filter(x => x.s > 0)
                    .sort((a, b) => b.s - a.s || byName(a.e, b.e)).map(x => x.e);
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
                Label { width: parent.width; elide: Text.ElideRight; text: item.modelData.name; font.pixelSize: Theme.px(14) }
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
                onPositionChanged: list.currentIndex = item.index
                onClicked: root.launch(item.modelData)
            }
        }
    }
    Row {
        anchors.centerIn: parent
        spacing: 12
        readonly property bool empty: root.walls ? wallpapers.count === 0 : list.count === 0
        opacity: empty ? 1 : 0
        scale: empty ? 1 : 0.5
        Behavior on opacity { Anim { type: Anim.Effects } }
        Behavior on scale { Anim {} }
        Icon { anchors.verticalCenter: parent.verticalCenter; text: "search"; size: 36; color: Theme.variant }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            Label { text: root.walls ? "No wallpapers" : "No results"; color: Theme.variant; font { pixelSize: Theme.px(16) } }
            Label { text: root.walls ? "Add images to ~/Pictures/Wallpapers" : "Try another word"; color: Theme.dim }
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
            text: root.commands ? "terminal" : "search"
            color: Theme.accent
            size: 20
        }
        Label {
            anchors { left: glass.right; leftMargin: 14; verticalCenter: glass.verticalCenter }
            opacity: input.text === "" ? 1 : 0
            Behavior on opacity { Anim { type: Anim.Effects } }
            text: "Type > for commands"
            color: Theme.dim
            font.pixelSize: Theme.px(14)
        }
        TextInput {
            id: input
            anchors { left: glass.right; leftMargin: 14; right: parent.right; rightMargin: 16; verticalCenter: glass.verticalCenter }
            focus: true
            clip: true
            Component.onCompleted: text = Shell.query
            color: Theme.text
            selectionColor: Theme.accent
            selectedTextColor: Theme.accentText
            font { family: Theme.textFont; pixelSize: Theme.px(14); weight: Font.Medium; variableAxes: ({ wght: 500 }) }
            Keys.onPressed: ev => {
                if (root.walls) {
                    if (ev.key === Qt.Key_Right || ev.key === Qt.Key_Down || ev.key === Qt.Key_Tab) wallpapers.incrementCurrentIndex();
                    else if (ev.key === Qt.Key_Left || ev.key === Qt.Key_Up || ev.key === Qt.Key_Backtab) wallpapers.decrementCurrentIndex();
                    else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) root.pick(wallpapers.currentItem?.modelData);
                    else return;
                    ev.accepted = true;
                    return;
                }
                const ctrl = ev.modifiers & Qt.ControlModifier;
                if (ev.key === Qt.Key_Down || ev.key === Qt.Key_Tab || (ctrl && ev.key === Qt.Key_N)) list.incrementCurrentIndex();
                else if (ev.key === Qt.Key_Up || ev.key === Qt.Key_Backtab || (ctrl && ev.key === Qt.Key_P)) list.decrementCurrentIndex();
                else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) root.launch(list.currentItem?.modelData);
                else return;
                ev.accepted = true;
            }
        }
    }
}
