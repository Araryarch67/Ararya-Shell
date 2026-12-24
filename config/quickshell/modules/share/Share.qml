import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services
import qs.modules.auth
import qs.modules.settings
import qs.modules.overview

// Asks what an app may see when it wants to share the screen. scripts/share.py brings the question and waits for the answer.
Scope {
    id: root
    property string at: ""             // folder of the question
    property int from: 0               // who waits for the answer
    property var ask: ({ windows: [], screens: [], spaces: [] })
    property string tab: "screens"
    property string chosen: ""
    property bool remember: false
    property bool drawing: false       // an area is being drawn, so we stay out of the way
    property real since: 0
    readonly property bool open: at !== "" && !drawing
    property bool alive: false
    onOpenChanged: if (open) { gone.stop(); alive = true; } else gone.start()
    Timer { id: gone; interval: 260 * Config.speed; onTriggered: root.alive = false }

    readonly property var tabs: [{ id: "screens", name: "Screen", icon: "desktop_windows" }, { id: "windows", name: "Window", icon: "web_asset" }, { id: "spaces", name: "Workspace", icon: "grid_view" }, { id: "area", name: "Area", icon: "crop_free" }]
        .filter(t => t.id === "area" ? ask.screens.length > 0 : ask[t.id].length > 0 || t.id === "windows")
    readonly property var items: tab === "screens" ? ask.screens.map(s => {
            const m = Hyprland.monitors.values.find(m => m.name === s.name);
            return { key: "screen:" + s.name, name: s.name.startsWith("eDP") ? "This laptop" : m?.lastIpcObject?.model || s.name, sub: `${s.name}, ${s.w} × ${s.h}`, ws: m?.activeWorkspace ?? null };
        }) : tab === "windows" ? ask.windows.map(w => {
            const app = DesktopEntries.heuristicLookup(w.app), top = Hyprland.toplevels.values.find(t => t.address === w.address) ?? null;
            return { key: "window:" + w.id, name: w.title || app?.name || w.app, sub: app?.name || w.app, top, icon: Quickshell.iconPath(app?.icon ?? "", "application-x-executable") };
        }) : tab === "spaces" ? ask.spaces.map(s => {
            const ws = Hyprland.workspaces.values.find(w => w.name === s.name) ?? null, n = ws?.toplevels.values.length ?? 0;
            return { key: "workspace-id:" + s.id, name: /^\d+$/.test(s.name) ? "Workspace " + s.name : s.name.startsWith("special") ? "Scratchpad" : s.name, sub: n === 0 ? "Empty" : n === 1 ? "1 window" : n + " windows", ws };
        }) : []

    function say(text) {
        if (at === "") return;
        out.path = at + "/answer";
        out.setText(text + "\n");
        at = ""; drawing = false;
    }
    function cancel() { say("cancel"); }
    // a key you were typing when this came up must not share anything
    function share() { if (chosen !== "" && Date.now() - since > 500) say((remember ? "r/" : "/") + chosen); }
    function pick(key) { if (chosen === key) share(); else chosen = key; }
    function draw() { drawing = true; pause.start(); }
    Timer { id: pause; interval: 300 * Config.speed + 60; onTriggered: if (root.at !== "") pen.running = true }
    FileView { id: out; atomicWrites: true; printErrors: false }
    Process {
        id: pen
        readonly property string tone: String(Theme.accent)
        // slurp waits for boxes on an open stdin
        command: ["setpriv", "--pdeathsig", "TERM", "sh", "-c", 'exec "$@" </dev/null', "sh", "slurp", "-f", "%o %X %Y %W %H", "-b", "#00000088", "-c", tone + "ff", "-s", "#00000000", "-w", "2"]
        stdout: StdioCollector { id: drawn }
        onExited: code => {
            const m = /^(\S+) (\d+) (\d+) (\d+) (\d+)$/.exec(drawn.text.trim());
            if (code === 0 && m && Number(m[4]) > 7 && Number(m[5]) > 7) root.say(`${root.remember ? "r/" : "/"}region:${m[1]}@${m[2]},${m[3]},${m[4]},${m[5]}`);
            else root.drawing = false;
        }
    }
    // the app may give up before you answer
    Process {
        running: root.at !== ""
        command: ["setpriv", "--pdeathsig", "TERM", "tail", "--pid=" + root.from, "-f", "/dev/null"]
        onExited: if (root.at !== "") { pen.running = false; root.at = ""; root.drawing = false; }
    }
    // a new one each time: one that gets another path may still have the old text
    Component { id: reader; FileView { blockLoading: true; printErrors: false } }
    IpcHandler {
        target: "share"
        function ask(folder: string, pid: int): string {
            if (root.at !== "") root.cancel();
            const file = reader.createObject(root, { path: folder + "/ask.json" });
            let q;
            try { q = JSON.parse(file.text()); } catch (e) { return "unreadable"; } finally { file.destroy(); }
            Shell.close();
            Hyprland.refreshMonitors(); Hyprland.refreshWorkspaces(); Hyprland.refreshToplevels();
            root.ask = q;
            root.tab = q.screens.length ? "screens" : "windows";
            root.chosen = ""; root.remember = q.remember === true; root.drawing = false;
            root.from = pid; root.since = Date.now(); root.at = folder;
            return "ok";
        }
        function asking(folder: string): string { return root.at === folder ? "yes" : "no"; }
    }

    LazyLoader {
        active: root.alive
        PanelWindow {
            id: win
            screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "ararya-share"
            WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            Item {
                id: stage
                anchors.fill: parent
                focus: true
                property bool made: false
                property real p: made && root.open ? 1 : 0
                Behavior on p { Anim { type: root.open ? Anim.Spatial : Anim.Accel; duration: (root.open ? 620 : 240) * Config.speed } }
                Component.onCompleted: { made = true; forceActiveFocus(); }
                function turn(n) { const i = root.tabs.findIndex(t => t.id === root.tab); root.tab = root.tabs[(i + n + root.tabs.length) % root.tabs.length].id; stage.forceActiveFocus(); }
                Keys.onPressed: ev => {
                    if (ev.key === Qt.Key_Escape) root.cancel();
                    else if (ev.modifiers & Qt.ControlModifier && (ev.key === Qt.Key_Tab || ev.key === Qt.Key_Backtab)) turn(ev.key === Qt.Key_Tab ? 1 : -1);
                    else if (root.tab === "area" && !nav.current() && (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter)) root.draw();
                    else { nav.press(ev); return; }
                    ev.accepted = true;
                }
                Keys.onReleased: ev => nav.release(ev)
                Rectangle { anchors.fill: parent; color: "black"; opacity: 0.55 * Math.min(1, stage.p) }
                MouseArea { anchors.fill: parent; hoverEnabled: true }

                Rectangle {
                    id: card
                    anchors.centerIn: parent
                    width: Math.min(900, parent.width - 80); height: body.implicitHeight + 52
                    radius: 32 + (1 - Math.min(1, stage.p)) * 80
                    color: Theme.base
                    border { width: 1; color: Theme.line }
                    clip: true
                    opacity: Math.min(1, stage.p * 1.6)
                    transform: [Scale { origin.x: card.width / 2; origin.y: card.height / 2; xScale: 0.7 + 0.3 * stage.p; yScale: 0.6 + 0.4 * stage.p }, Translate { y: 90 * (1 - stage.p) }]
                    Behavior on height { enabled: stage.p > 0.9; Anim {} }

                    Column {
                        id: body
                        x: 26; y: 26; width: parent.width - 52; spacing: 18
                        Item {
                            id: head
                            Enter { of: head; order: 1; zoom: 1 }
                            width: parent.width; height: 56
                            Cookie {
                                id: badge
                                width: 56; height: 56
                                color: Theme.selected
                                NumberAnimation on rotation { from: 0; to: 360; duration: 16000; loops: Animation.Infinite; running: root.open && !Config.calm }
                            }
                            Icon { anchors.centerIn: badge; text: "screen_share"; size: 25; filled: true; color: Theme.selectedText }
                            Column {
                                anchors { left: badge.right; leftMargin: 16; right: parent.right; verticalCenter: parent.verticalCenter } spacing: 2
                                Label { text: "Share your screen"; bold: true; font.pixelSize: Theme.px(21) }
                                Label { width: parent.width; elide: Text.ElideRight; color: Theme.dim; text: "An app wants to see it. Pick what it gets, the rest stays yours." }
                            }
                        }
                        Rectangle {
                            id: bar
                            Enter { of: bar; order: 2; zoom: 0.96 }
                            readonly property real part: (width - 8) / root.tabs.length
                            width: parent.width; height: 46; radius: 23; color: Theme.card
                            Rectangle {
                                x: 4 + bar.part * Math.max(0, root.tabs.findIndex(t => t.id === root.tab)); y: 4
                                width: bar.part; height: 38; radius: 19; color: Theme.accent
                                Behavior on x { Anim {} }
                            }
                            Repeater {
                                model: root.tabs
                                Item {
                                    id: tab
                                    required property var modelData
                                    required property int index
                                    readonly property bool on: root.tab === modelData.id
                                    readonly property real radius: 19
                                    x: 4 + bar.part * index; y: 4; width: bar.part; height: 38
                                    Row {
                                        anchors.centerIn: parent; spacing: 8
                                        Icon { anchors.verticalCenter: parent.verticalCenter; text: tab.modelData.icon; size: 18; filled: tab.on; color: tab.on ? Theme.accentText : Theme.variant }
                                        Label { anchors.verticalCenter: parent.verticalCenter; text: tab.modelData.name; bold: tab.on; color: tab.on ? Theme.accentText : Theme.variant }
                                    }
                                    StateLayer { navFirst: tab.on && root.tab === "area"; tint: tab.on ? Theme.accentText : Theme.text; onClicked: { if (!tab.on) { root.chosen = ""; root.tab = tab.modelData.id; } } }
                                }
                            }
                        }
                        Flickable {
                            id: view
                            visible: root.tab !== "area"
                            width: parent.width; height: root.items.length ? Math.min(contentHeight, win.height - 380) : 200
                            contentHeight: grid.implicitHeight
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            readonly property int cols: root.items.length < 3 ? 2 : 3
                            Flow {
                                id: grid
                                x: root.items.length === 1 ? (parent.width - cell) / 2 : 0
                                readonly property real cell: root.items.length === 1 ? Math.min(560, view.width) : (view.width - 14 * (view.cols - 1)) / view.cols - 0.01
                                width: view.width; spacing: 14
                                Repeater {
                                    model: root.items
                                    Rectangle {
                                        id: thing
                                        required property var modelData
                                        required property int index
                                        readonly property bool on: root.chosen === modelData.key
                                        Enter { of: thing; order: 3 + thing.index; dy: 34 }
                                        width: grid.cell; height: shot.height + 62
                                        radius: on ? 34 : 22            // the shape answers too
                                        Behavior on radius { Anim { type: Anim.FastSpatial } }
                                        color: on ? Theme.selected : Theme.card
                                        Behavior on color { CAnim {} }
                                        ClippingRectangle {
                                            id: shot
                                            x: 8; y: 8; width: parent.width - 16; height: Math.round(width * 10 / 16); radius: thing.radius - 7
                                            color: Theme.surface
                                            Loader {
                                                anchors.fill: parent
                                                sourceComponent: root.tab === "windows" ? one : room
                                                Component { id: room; Room { ws: thing.modelData.ws ?? null } }
                                                Component {
                                                    id: one
                                                    Item {
                                                        IconImage { anchors.centerIn: parent; visible: !pic.hasContent; implicitSize: 56; source: thing.modelData.icon ?? "" }
                                                        Preview {
                                                            id: pic
                                                            readonly property real ratio: sourceSize.height > 0 ? sourceSize.width / sourceSize.height : 1.6
                                                            anchors.centerIn: parent
                                                            width: Math.min(parent.width, parent.height * ratio); height: width / ratio
                                                            window: thing.modelData.top?.wayland ?? null
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                        Row {
                                            anchors { left: parent.left; leftMargin: 14; right: mark.left; rightMargin: 8; top: shot.bottom; bottom: parent.bottom }
                                            spacing: 10
                                            IconImage { id: app; visible: !!thing.modelData.icon; anchors.verticalCenter: parent.verticalCenter; implicitSize: 26; source: thing.modelData.icon ?? "" }
                                            Column {
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: parent.width - (app.visible ? 36 : 0)
                                                Label { width: parent.width; elide: Text.ElideRight; text: thing.modelData.name; bold: thing.on; color: thing.on ? Theme.selectedText : Theme.text }
                                                Label { width: parent.width; elide: Text.ElideRight; text: thing.modelData.sub; color: thing.on ? Theme.selectedText : Theme.dim; opacity: thing.on ? 0.75 : 1; font.pixelSize: Theme.px(12) }
                                            }
                                        }
                                        Icon {
                                            id: mark
                                            anchors { right: parent.right; rightMargin: 14; verticalCenter: shot.bottom; verticalCenterOffset: 31 }
                                            text: "check_circle"; filled: true; size: 22; color: Theme.accent
                                            scale: thing.on ? 1 : 0
                                            Behavior on scale { Anim { type: Anim.FastSpatial } }
                                        }
                                        StateLayer { navFirst: thing.index === 0; onClicked: root.pick(thing.modelData.key) }
                                    }
                                }
                            }
                            Column {
                                visible: root.items.length === 0
                                anchors.centerIn: parent; spacing: 6
                                Icon { anchors.horizontalCenter: parent.horizontalCenter; text: "web_asset_off"; size: 40; color: Theme.variant }
                                Label { anchors.horizontalCenter: parent.horizontalCenter; text: "No open windows"; color: Theme.dim }
                            }
                        }
                        Rectangle {
                            id: area
                            visible: root.tab === "area"
                            width: parent.width; height: 230; radius: 24; color: Theme.card
                            Column {
                                anchors.centerIn: parent; spacing: 12
                                Icon { anchors.horizontalCenter: parent.horizontalCenter; text: "crop_free"; size: 46; color: Theme.accent }
                                Label { anchors.horizontalCenter: parent.horizontalCenter; text: "Drag over the part you want to share. Esc brings you back here."; color: Theme.variant }
                                Btn { anchors.horizontalCenter: parent.horizontalCenter; implicitHeight: 42; radius: 21; main: true; icon: "draw"; word: "Draw an area"; onClicked: root.draw() }
                            }
                        }
                        Item {
                            id: foot
                            Enter { of: foot; order: 5; zoom: 1 }
                            width: parent.width; height: 42
                            Toggle { id: keep; anchors.verticalCenter: parent.verticalCenter; on: root.remember; onToggled: root.remember = !root.remember }
                            Column {
                                anchors { left: keep.right; leftMargin: 14; verticalCenter: parent.verticalCenter }
                                Label { text: "Remember my choice" }
                                Label { text: "This app can share it again without asking"; color: Theme.dim; font.pixelSize: Theme.px(12) }
                            }
                            Row {
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: 10
                                Btn { implicitHeight: 42; radius: 21; word: "Cancel"; onClicked: root.cancel() }
                                Btn { visible: root.tab !== "area"; implicitHeight: 42; radius: 21; main: true; icon: "screen_share"; word: "Share"; enabled: root.chosen !== ""; opacity: enabled ? 1 : 0.4; Behavior on opacity { Anim { type: Anim.Effects } } onClicked: root.share() }
                            }
                        }
                    }
                }
                Navigator { id: nav; within: card }
            }
        }
    }
}
