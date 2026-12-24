import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services
import qs.modules.settings

// The screen is photographed first; everything happens on that still picture:
// save or copy an area, draw on it, read its text, pick a color, or choose what to record.
Scope {
    id: root
    property bool open: false
    property bool busy: false
    property string mode: "save"
    property string monitor
    property string shot
    property var windows: []
    property point origin              // of this monitor on the whole desktop
    property var edit: null            // area being drawn on, in pixels of the picture
    readonly property var modes: [
        { id: "save", name: "Area", icon: "crop", help: "Drag an area, click a window, or press Enter for the whole screen" },
        { id: "draw", name: "Draw", icon: "draw", help: "Choose an area, then draw on it or hide things" },
        { id: "text", name: "Text", icon: "text_fields", help: "Choose an area to copy the words in it" },
        { id: "color", name: "Color", icon: "colorize", help: "Click to copy the color under the pointer" },
        { id: "record", name: "Record", icon: "videocam", help: "Choose what to record: an area, a window, or Enter for the whole screen" }
    ]
    readonly property string tab: mode === "copy" ? "save" : mode

    function start(m) {
        if (open || busy) return;
        busy = true;
        mode = m;
        monitor = Hyprland.focusedMonitor?.name ?? Quickshell.screens[0].name;
        shot = `${Quickshell.env("XDG_RUNTIME_DIR")}/ararya-shot-${Date.now()}.ppm`;
        grab.running = true;
        clients.running = true;
    }
    function cancel() {
        open = false;
        edit = null;
        Quickshell.execDetached(["rm", "-f", shot]);
    }
    function finish(x, y, w, h, area) {
        const crop = [w, h, x, y].join(":");
        if (mode === "draw") { edit = Qt.rect(x, y, w, h); return; }
        open = false;
        if (mode === "record") {
            Quickshell.execDetached(["rm", "-f", shot]);
            const s = Quickshell.screens.find(v => v.name === monitor);
            const all = area.width >= s.width - 1 && area.height >= s.height - 1;
            wait.place = all ? "" : `${Math.round(origin.x + area.x)},${Math.round(origin.y + area.y)} ${Math.round(area.width)}x${Math.round(area.height)}`;
            wait.start();
        } else Quickshell.execDetached([Quickshell.shellPath(mode === "text" ? "scripts/ocr.sh" : "modules/screenshot/save.sh"), shot, crop, mode]);
    }
    // a finished drawing
    function keep(file, how) {
        open = false;
        edit = null;
        Quickshell.execDetached(["rm", "-f", shot]);
        Quickshell.execDetached([Quickshell.shellPath("modules/screenshot/save.sh"), file, "", how]);
    }
    function color(hex) {
        cancel();
        const n = parseInt(hex.slice(1), 16), rgb = `rgb(${n >> 16}, ${n >> 8 & 255}, ${n & 255})`;
        Quickshell.execDetached(["sh", "-c", 'printf %s "$1" | wl-copy; notify-send -i color-picker -a "Color picker" "$1 copied" "$2"', "sh", hex, rgb]);
    }
    Timer { id: wait; property string place; interval: 350; onTriggered: Recorder.start(root.monitor, place) }   // until this overlay is gone

    Connections { target: Shell; function onShot(mode) { root.start(mode); } }
    IpcHandler {
        target: "screenshot"
        function area(): void { root.start("save"); }
        function copy(): void { root.start("copy"); }
        function draw(): void { root.start("draw"); }
        function text(): void { root.start("text"); }
        function color(): void { root.start("color"); }
        function record(): void { if (Recorder.on) Recorder.stop(); else root.start("record"); }
        function cancel(): void { if (root.open) root.cancel(); }
    }
    Process {
        id: grab
        command: ["grim", "-t", "ppm", "-o", root.monitor, root.shot]
        onExited: code => {
            root.busy = false;
            if (code === 0) root.open = true;
            else Quickshell.execDetached(["notify-send", "-u", "critical", "Screenshot failed"]);
        }
    }
    // jendela yang terlihat, yang paling atas lebih dulu
    Process {
        id: clients
        command: ["sh", "-c", "hyprctl monitors -j; echo '@@'; hyprctl clients -j"]
        stdout: StdioCollector {
            onStreamFinished: {
                const [mons, all] = text.split("\n@@\n").map(s => JSON.parse(s));
                const m = mons.find(v => v.name === root.monitor);
                if (!m) return;
                root.origin = Qt.point(m.x, m.y);
                const top = m.specialWorkspace?.id || 0;
                root.windows = all
                    .filter(c => c.mapped && !c.hidden && (c.workspace.id === m.activeWorkspace.id || (top !== 0 && c.workspace.id === top)))
                    .sort((a, b) => (b.workspace.id === top) - (a.workspace.id === top) || b.floating - a.floating || a.focusHistoryID - b.focusHistoryID)
                    .map(c => Qt.rect(c.at[0] - m.x, c.at[1] - m.y, c.size[0], c.size[1]));
            }
        }
    }

    LazyLoader {
        active: root.open
        PanelWindow {
            id: win
            screen: Quickshell.screens.find(s => s.name === root.monitor) ?? Quickshell.screens[0]
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "black"
            WlrLayershell.namespace: "ararya-screenshot"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            Image {
                id: frozen
                anchors.fill: parent
                source: "file://" + root.shot
                cache: false
            }

            Item {
                id: pick
                anchors.fill: parent
                focus: !root.edit
                visible: !root.edit
                readonly property bool eye: root.mode === "color"
                property point from
                property bool dragging: false
                property rect sel: Qt.rect(0, 0, 0, 0)
                readonly property bool any: !eye && sel.width > 0 && sel.height > 0
                // what is drawn; while dragging it follows the mouse exactly
                property bool glide: false
                onAnyChanged: glide = false
                onSelChanged: Qt.callLater(() => { if (pick) pick.glide = pick.any && !pick.dragging; })
                property real vx: sel.x
                property real vy: sel.y
                property real vw: sel.width
                property real vh: sel.height
                Behavior on vx { enabled: pick.glide && !pick.dragging; Anim { type: Anim.Decel; duration: 280 * Config.s.speed } }
                Behavior on vy { enabled: pick.glide && !pick.dragging; Anim { type: Anim.Decel; duration: 280 * Config.s.speed } }
                Behavior on vw { enabled: pick.glide && !pick.dragging; Anim { type: Anim.Decel; duration: 280 * Config.s.speed } }
                Behavior on vh { enabled: pick.glide && !pick.dragging; Anim { type: Anim.Decel; duration: 280 * Config.s.speed } }
                property real dark: 0
                property real shade: eye ? 0 : dark
                Behavior on shade { Anim { type: Anim.Effects } }
                Anim on dark { to: 0.45; type: Anim.Effects; duration: 300 * Config.s.speed }

                function hoverWindow(x, y) {
                    const w = root.windows.find(r => x >= r.x && x < r.x + r.width && y >= r.y && y < r.y + r.height);
                    if (!w) { sel = Qt.rect(0, 0, 0, 0); return; }
                    const l = Math.max(0, w.x), t = Math.max(0, w.y);
                    sel = Qt.rect(l, t, Math.min(width, w.x + w.width) - l, Math.min(height, w.y + w.height) - t);
                }
                function take(r) {
                    const k = frozen.implicitWidth / width;
                    const x = Math.round(r.x * k), y = Math.round(r.y * k);
                    const w = Math.min(frozen.implicitWidth - x, Math.round(r.width * k)), h = Math.min(frozen.implicitHeight - y, Math.round(r.height * k));
                    if (w > 1 && h > 1) root.finish(x, y, w, h, r);
                }
                Keys.onEscapePressed: root.cancel()
                Keys.onReturnPressed: if (eye) root.color(lens.hex); else take(Qt.rect(0, 0, width, height))
                Keys.onEnterPressed: if (eye) root.color(lens.hex); else take(Qt.rect(0, 0, width, height))
                Keys.onPressed: ev => {
                    const n = ev.key - Qt.Key_1, now = root.modes.findIndex(m => m.id === root.tab);
                    if (n >= 0 && n < root.modes.length) root.mode = root.modes[n].id;
                    else if (ev.key === Qt.Key_Tab) root.mode = root.modes[(now + 1) % root.modes.length].id;
                    else return;
                    ev.accepted = true;
                }

                // bagian di luar pilihan digelapkan
                component Dim: Rectangle { color: "#000000"; opacity: pick.shade }
                Dim { width: parent.width; height: pick.any ? pick.vy : parent.height }
                Dim { visible: pick.any; y: pick.vy + pick.vh; width: parent.width; height: parent.height - y }
                Dim { visible: pick.any; y: pick.vy; width: pick.vx; height: pick.vh }
                Dim { visible: pick.any; x: pick.vx + pick.vw; y: pick.vy; width: parent.width - x; height: pick.vh }
                Rectangle {
                    visible: pick.any
                    x: pick.vx - 2; y: pick.vy - 2
                    width: pick.vw + 4; height: pick.vh + 4
                    color: "transparent"
                    border { width: 2; color: root.mode === "record" ? Theme.critical : Theme.accent }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.CrossCursor
                    onPressed: mouse => {
                        if (mouse.button === Qt.RightButton) root.cancel();
                        else if (pick.eye) { lens.look(mouse.x, mouse.y); lens.click = true; }
                        else pick.from = Qt.point(mouse.x, mouse.y);
                    }
                    onPositionChanged: mouse => {
                        lens.look(mouse.x, mouse.y);
                        if (pick.eye) return;
                        if (!pressed) { pick.hoverWindow(mouse.x, mouse.y); return; }
                        const x = Math.max(0, Math.min(width, mouse.x)), y = Math.max(0, Math.min(height, mouse.y));
                        if (!pick.dragging && Math.hypot(x - pick.from.x, y - pick.from.y) < 6) return;
                        pick.dragging = true;
                        pick.sel = Qt.rect(Math.min(x, pick.from.x), Math.min(y, pick.from.y), Math.abs(x - pick.from.x), Math.abs(y - pick.from.y));
                    }
                    onReleased: mouse => {
                        if (mouse.button !== Qt.LeftButton || pick.eye) return;
                        if (!pick.dragging) pick.hoverWindow(mouse.x, mouse.y);
                        pick.dragging = false;
                        if (pick.any) pick.take(pick.sel);
                    }
                }

                // ukuran pilihan
                Rectangle {
                    visible: pick.any
                    readonly property real k: frozen.implicitWidth / Math.max(1, win.width)
                    x: Math.max(8, Math.min(parent.width - width - 8, pick.vx + (pick.vw - width) / 2))
                    y: pick.vy + pick.vh + 10 + height < parent.height ? pick.vy + pick.vh + 10 : pick.vy + pick.vh - height - 10
                    width: size.implicitWidth + 24; height: 28; radius: 14
                    color: root.mode === "record" ? Theme.critical : Theme.accent
                    Label { id: size; anchors.centerIn: parent; bold: true; color: Theme.accentText; text: `${Math.round(pick.sel.width * parent.k)} \u00d7 ${Math.round(pick.sel.height * parent.k)}` }
                }
                // magnifier for the color picker
                Item {
                    id: lens
                    property point at: Qt.point(0, 0)
                    property string hex: "#000000"
                    property bool click: false
                    readonly property real k: frozen.implicitWidth / Math.max(1, win.width)
                    readonly property int cells: 13
                    function look(x, y) {
                        at = Qt.point(Math.max(0, Math.min(frozen.implicitWidth - 1, Math.floor(x * k))), Math.max(0, Math.min(frozen.implicitHeight - 1, Math.floor(y * k))));
                        if (pick.eye) eyes.write(`${at.x} ${at.y}\n`);
                    }
                    visible: opacity > 0
                    opacity: pick.eye ? 1 : 0; scale: pick.eye ? 1 : 0.5
                    Behavior on opacity { Anim { type: Anim.Effects } }
                    Behavior on scale { Anim { type: Anim.FastSpatial } }
                    width: 156; height: 206
                    x: at.x / k + 28 + width < win.width ? at.x / k + 28 : at.x / k - width - 28
                    y: Math.max(8, Math.min(win.height - height - 8, at.y / k + 24))
                    Rectangle { anchors.fill: parent; radius: 26; color: Theme.base }
                    ClippingRectangle {
                        x: 8; y: 8; width: 140; height: 140; radius: 20; color: "black"
                        ShaderEffectSource {
                            anchors.fill: parent; smooth: false; live: true
                            sourceItem: frozen
                            sourceRect: Qt.rect((lens.at.x - 6) / lens.k, (lens.at.y - 6) / lens.k, lens.cells / lens.k, lens.cells / lens.k)
                            textureSize: Qt.size(lens.cells, lens.cells)
                        }
                        Rectangle { anchors.centerIn: parent; width: 140 / lens.cells + 4; height: width; radius: 3; color: "transparent"; border { width: 2; color: "white" } Rectangle { anchors { fill: parent; margins: -1 } radius: 4; color: "transparent"; border { width: 1; color: "#80000000" } } }
                    }
                    Rectangle { x: 14; y: 163; width: 28; height: 28; radius: 14; color: lens.hex; border { width: 1; color: Theme.line } }
                    Label { x: 52; y: 168; text: lens.hex.toUpperCase(); bold: true; font.family: Config.s.termFont; font.pixelSize: Theme.px(15) }
                    // reads pixels straight from the picture, so the value is exact
                    Process {
                        id: eyes
                        running: pick.eye
                        stdinEnabled: true
                        command: ["python3", "-I", Quickshell.shellPath("scripts/pixel.py"), root.shot]
                        onStarted: write(`${lens.at.x} ${lens.at.y}\n`)
                        stdout: SplitParser { onRead: line => { lens.hex = line; if (lens.click) { lens.click = false; root.color(line); } } }
                    }
                }

                // what to do, steps aside while dragging
                Rectangle {
                    id: bar
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: pick.dragging ? -height - 20 : 24
                    Behavior on y { Anim {} }
                    width: Math.max(tabs.width, tips.implicitWidth, sounds.visible ? sounds.width : 0) + 32; height: 44 + 16 + 30 + (sounds.visible ? 42 : 0)
                    Behavior on width { Anim {} }
                    Behavior on height { Anim {} }
                    radius: 30; color: Theme.base; border { width: 1; color: Theme.line }
                    Enter { of: bar; dy: -50; zoom: 0.9 }
                    MouseArea { anchors.fill: parent }
                    Item {
                        id: tabs
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 10; width: row.width; height: 44
                        Rectangle {
                            readonly property Item at: cells.count ? cells.itemAt(root.modes.findIndex(m => m.id === root.tab)) : null
                            x: at?.x ?? 0; width: at?.width ?? 0; height: 44; radius: 22
                            color: root.mode === "record" ? Theme.critical : Theme.accent
                            Behavior on x { Anim {} }
                            Behavior on width { Anim {} }
                            Behavior on color { CAnim {} }
                        }
                        Row {
                            id: row
                            Repeater {
                                id: cells
                                model: root.modes
                                Rectangle {
                                    id: cell
                                    required property var modelData
                                    readonly property bool on: root.tab === modelData.id
                                    readonly property color fg: on ? (modelData.id === "record" ? Theme.base : Theme.accentText) : Theme.variant
                                    width: inside.width + 32; height: 44; radius: 22; color: "transparent"
                                    Row {
                                        id: inside
                                        anchors.centerIn: parent; spacing: 7
                                        Icon { anchors.verticalCenter: parent.verticalCenter; text: cell.modelData.icon; size: 19; filled: cell.on; color: cell.fg }
                                        Label { anchors.verticalCenter: parent.verticalCenter; text: cell.modelData.name; bold: cell.on; color: cell.fg }
                                    }
                                    StateLayer { onClicked: root.mode = cell.modelData.id }
                                }
                            }
                        }
                    }
                    Label { id: tips; anchors.horizontalCenter: parent.horizontalCenter; y: 62; text: root.modes.find(m => m.id === root.tab).help + ". Esc cancels"; color: Theme.dim; font.pixelSize: Theme.px(12) }
                    Chips {
                        id: sounds
                        visible: root.mode === "record"
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 88
                        width: 334
                        options: [{ name: "Computer sound", value: "system" }, { name: "Microphone", value: "mic" }, { name: "No sound", value: "none" }]
                        value: Config.s.recSound
                        onPicked: v => Config.s.recSound = v
                    }
                }
            }
            Loader {
                anchors.fill: parent
                active: !!root.edit
                focus: active
                sourceComponent: Editor {
                    photo: frozen; area: root.edit; k: frozen.implicitWidth / Math.max(1, win.width)
                    onDone: (file, how) => root.keep(file, how)
                    onQuit: root.cancel()
                }
            }
        }
    }
}
