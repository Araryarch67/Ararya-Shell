import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.config
import qs.components

// Screenshot area: layar dipotret dulu, lalu area dipilih di atas gambar beku itu.
Scope {
    id: root
    property bool open: false
    property bool busy: false
    property string mode: "save"
    property string monitor
    property string shot
    property var windows: []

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
        Quickshell.execDetached(["rm", "-f", shot]);
    }
    function finish(x, y, w, h) {
        open = false;
        Quickshell.execDetached([Quickshell.shellPath("modules/screenshot/save.sh"), shot, [w, h, x, y].join(":"), mode]);
    }

    IpcHandler {
        target: "screenshot"
        function area(): void { root.start("save"); }
        function copy(): void { root.start("copy"); }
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
                focus: true
                property point from
                property bool dragging: false
                property rect sel: Qt.rect(0, 0, 0, 0)
                readonly property bool any: sel.width > 0 && sel.height > 0
                // what is drawn; while dragging it follows the mouse exactly
                property bool glide: false
                onAnyChanged: glide = false
                onSelChanged: Qt.callLater(() => glide = any && !dragging)
                property real vx: sel.x
                property real vy: sel.y
                property real vw: sel.width
                property real vh: sel.height
                Behavior on vx { enabled: pick.glide && !pick.dragging; Anim { type: Anim.Decel; duration: 280 * Config.s.speed } }
                Behavior on vy { enabled: pick.glide && !pick.dragging; Anim { type: Anim.Decel; duration: 280 * Config.s.speed } }
                Behavior on vw { enabled: pick.glide && !pick.dragging; Anim { type: Anim.Decel; duration: 280 * Config.s.speed } }
                Behavior on vh { enabled: pick.glide && !pick.dragging; Anim { type: Anim.Decel; duration: 280 * Config.s.speed } }
                property real shade: 0
                Anim on shade { to: 0.45; type: Anim.Effects; duration: 300 * Config.s.speed }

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
                    if (w > 1 && h > 1) root.finish(x, y, w, h);
                }
                Keys.onEscapePressed: root.cancel()
                Keys.onReturnPressed: take(Qt.rect(0, 0, width, height))
                Keys.onEnterPressed: take(Qt.rect(0, 0, width, height))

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
                    border { width: 2; color: Theme.accent }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.CrossCursor
                    onPressed: mouse => {
                        if (mouse.button === Qt.RightButton) root.cancel();
                        else pick.from = Qt.point(mouse.x, mouse.y);
                    }
                    onPositionChanged: mouse => {
                        if (!pressed) { pick.hoverWindow(mouse.x, mouse.y); return; }
                        const x = Math.max(0, Math.min(width, mouse.x)), y = Math.max(0, Math.min(height, mouse.y));
                        if (!pick.dragging && Math.hypot(x - pick.from.x, y - pick.from.y) < 6) return;
                        pick.dragging = true;
                        pick.sel = Qt.rect(Math.min(x, pick.from.x), Math.min(y, pick.from.y), Math.abs(x - pick.from.x), Math.abs(y - pick.from.y));
                    }
                    onReleased: mouse => {
                        if (mouse.button !== Qt.LeftButton) return;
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
                    color: Theme.accent
                    Label { id: size; anchors.centerIn: parent; bold: true; color: Theme.accentText; text: `${Math.round(pick.sel.width * parent.k)} \u00d7 ${Math.round(pick.sel.height * parent.k)}` }
                }
                // petunjuk, hilang begitu mulai menarik
                Rectangle {
                    anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 28 }
                    width: help.implicitWidth + 40; height: 40; radius: 20
                    color: Theme.base
                    opacity: pick.dragging ? 0 : 1
                    Behavior on opacity { Anim { type: Anim.Effects } }
                    Label { id: help; anchors.centerIn: parent; text: "Drag to select an area, click for a window, Enter for full screen, Esc to cancel" }
                }
            }
        }
    }
}
