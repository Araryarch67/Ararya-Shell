import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services

// Every workspace with live previews of its windows (SUPER + Tab).
// The workspace in use shrinks into its place in the grid, and the chosen one grows back out of it.
Scope {
    id: root
    property bool open: false
    property real p: 0                 // 0: the chosen workspace fills the screen, 1: the grid
    property bool leaving: false
    property int target: 1             // workspace the zoom is centred on
    property int selected: 1

    readonly property var monitor: Hyprland.focusedMonitor
    readonly property var ids: {
        const used = Hyprland.workspaces.values.filter(w => w.id > 0 && w.id < 100).map(w => w.id);
        const last = Math.max(Config.s.workspaces, Hyprland.focusedWorkspace?.id ?? 1, ...used);
        const out = Array.from({ length: last }, (_, i) => i + 1);
        // scratchpads only while something is in them
        for (const w of Hyprland.workspaces.values) if (w.id < 0 && w.name.startsWith("special") && w.toplevels.values.length > 0) out.push(w.id);
        return out;
    }

    function show() {
        if (open) return;
        Shell.close();
        out.stop();
        Hyprland.refreshMonitors();
        Hyprland.refreshWorkspaces();
        Hyprland.refreshToplevels();
        selected = target = Hyprland.focusedWorkspace?.id ?? 1;
        leaving = false;
        p = 0;
        seen = null;
        open = true;
        enter.restart();
    }
    function hide(id = 0) {
        if (!open || leaving) return;
        enter.stop();
        leaving = true;
        target = id || (Hyprland.focusedWorkspace?.id ?? 1);
        out.start();
    }
    function go(id) {
        if (!open || leaving) return;
        const w = Hyprland.workspaces.values.find(x => x.id === id);
        if (id < 0) Hyprland.dispatch(`hl.dsp.workspace.toggle_special("${(w?.name ?? "").replace("special:", "")}")`);
        else if (id !== Hyprland.focusedWorkspace?.id) Hyprland.dispatch(`hl.dsp.focus({ workspace = ${id} })`);
        hide(id);
    }
    function pick(top) {
        if (!open || leaving) return;
        const id = top.workspace?.id ?? 1;
        Hyprland.dispatch(`hl.dsp.focus({ window = "address:0x${top.address}" })`);
        hide(id);
    }
    function send(top, id) {
        const w = Hyprland.workspaces.values.find(x => x.id === id);
        Hyprland.dispatch(`hl.dsp.window.move({ workspace = "${id < 0 ? w.name : id}", window = "address:0x${top.address}", follow = false })`);
        settle.restart();
    }
    // cards moving under a resting mouse do not count as pointing at them
    property var seen: null
    function hover(id, at) {
        if (seen && p === 1 && Math.hypot(at.x - seen.x, at.y - seen.y) > 2) selected = id;
        if (!seen || p === 1) seen = at;
    }
    Timer { id: settle; interval: 60; onTriggered: { Hyprland.refreshWorkspaces(); Hyprland.refreshToplevels(); } }

    SequentialAnimation {
        id: enter
        PauseAnimation { duration: 70 }      // the first pictures arrive
        NumberAnimation { target: root; property: "p"; to: 1; duration: 620 * Config.s.speed; easing { type: Easing.BezierSpline; bezierCurve: [0.3, 0, 0.1, 1, 1, 1] } }
    }
    SequentialAnimation {
        id: out
        NumberAnimation { target: root; property: "p"; to: 0; duration: 460 * Config.s.speed; easing { type: Easing.BezierSpline; bezierCurve: [0.3, 0, 0.1, 1, 1, 1] } }
        ScriptAction { script: { root.open = false; root.leaving = false; } }
    }

    IpcHandler {
        target: "overview"
        function toggle(): void { if (root.open) root.hide(); else root.show(); }
    }

    LazyLoader {
        active: root.open
        PanelWindow {
            id: win
            screen: Quickshell.screens.find(s => s.name === root.monitor?.name) ?? Quickshell.screens[0]
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.namespace: "ararya-overview"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            readonly property int cols: {
                const n = root.ids.length;
                return n <= 3 ? n : n === 4 ? 2 : n <= 9 ? 3 : n <= 12 ? 4 : 5;
            }
            readonly property int rows: Math.ceil(root.ids.length / cols)
            readonly property int gap: 28
            readonly property int caption: 34
            // the largest card that lets the whole grid fit
            readonly property real cardW: Math.min((width - 160 - gap * (cols - 1)) / cols, ((height - 130 - gap * (rows - 1)) / rows - caption) * width / height, width * 0.4)
            readonly property real cardH: cardW * height / width
            function spot(i) {
                const row = Math.floor(i / cols), inRow = row === rows - 1 ? root.ids.length - row * cols : cols;
                const wide = inRow * cardW + (inRow - 1) * gap, high = rows * (cardH + caption) + (rows - 1) * gap;
                return Qt.point((width - wide) / 2 + (i % cols) * (cardW + gap), (height - high) / 2 + row * (cardH + caption + gap));
            }
            readonly property point aim: spot(Math.max(0, root.ids.indexOf(root.target)))

            Rectangle {
                anchors.fill: parent
                color: Theme.base
                opacity: Math.min(1, root.p * 3)
                MouseArea { anchors.fill: parent; onClicked: root.hide() }
            }

            Item {
                id: stage
                focus: true
                width: win.width; height: win.height
                // from the chosen card filling the screen to the grid at its own size
                readonly property real far: win.width / win.cardW
                readonly property real zoom: Math.pow(far, 1 - root.p)
                readonly property real t: far > 1 ? (zoom - 1) / (far - 1) : 0
                transform: [
                    Scale { xScale: stage.zoom; yScale: stage.zoom },
                    Translate { x: -win.aim.x * stage.far * stage.t; y: -win.aim.y * stage.far * stage.t }
                ]
                opacity: Math.min(1, root.p * 8 + 0.01)

                Keys.onPressed: ev => {
                    const at = root.ids.indexOf(root.selected), n = root.ids.length;
                    const to = i => root.selected = root.ids[Math.max(0, Math.min(n - 1, i))];
                    if (ev.key === Qt.Key_Escape) root.hide();
                    else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter || ev.key === Qt.Key_Space) root.go(root.selected);
                    else if (ev.key === Qt.Key_Right) to(at + 1);
                    else if (ev.key === Qt.Key_Left) to(at - 1);
                    else if (ev.key === Qt.Key_Down) to(at + win.cols);
                    else if (ev.key === Qt.Key_Up) to(at - win.cols);
                    else if (ev.key === Qt.Key_Tab) to((at + 1) % n);
                    else if (ev.key === Qt.Key_Backtab) to((at + n - 1) % n);
                    else if (ev.key >= Qt.Key_0 && ev.key <= Qt.Key_9) root.go(ev.key === Qt.Key_0 ? 10 : ev.key - Qt.Key_0);
                    else return;
                    ev.accepted = true;
                }

                Repeater {
                    model: ScriptModel { values: root.ids }
                    Item {
                        id: card
                        required property int modelData
                        required property int index
                        readonly property var ws: Hyprland.workspaces.values.find(w => w.id === modelData) ?? null
                        readonly property bool active: modelData === Hyprland.focusedWorkspace?.id
                        readonly property bool chosen: modelData === root.selected
                        readonly property bool aimed: modelData === root.target
                        readonly property point at: win.spot(index)
                        // the monitor this workspace is on decides where its windows sit
                        readonly property var mon: ws?.monitor ?? root.monitor
                        readonly property var geo: mon?.lastIpcObject ?? ({})
                        readonly property bool turned: (geo.transform ?? 0) % 2 === 1
                        readonly property real monW: ((turned ? mon?.height : mon?.width) ?? win.width) / (mon?.scale || 1)
                        readonly property real monH: ((turned ? mon?.width : mon?.height) ?? win.height) / (mon?.scale || 1)
                        readonly property real k: Math.min(win.cardW / monW, win.cardH / monH)
                        readonly property var tops: (ws?.toplevels.values ?? []).filter(t => t.lastIpcObject?.size)
                        x: at.x; y: at.y
                        width: win.cardW; height: win.cardH
                        // the lifted window stays above the other cards
                        z: holding ? 2 : (aimed && root.p < 1 ? 1 : 0)
                        property bool holding: false
                        // neighbours arrive a little later than the workspace in use
                        readonly property real late: aimed ? 1 : Math.max(0, Math.min(1, (root.p - 0.08 * Math.min(5, index) * (root.leaving ? 0 : 1)) * 1.7))
                        opacity: late
                        scale: 0.86 + 0.14 * late

                        ClippingRectangle {
                            anchors.fill: parent
                            radius: 18 * root.p
                            color: Theme.card
                            Image {
                                anchors.fill: parent
                                source: Wallpapers.url(Wallpapers.current)
                                sourceSize: Qt.size(1280, 800)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: false
                            }
                            Rectangle { anchors.fill: parent; color: "black"; opacity: (card.chosen || drop.containsDrag ? 0 : 0.35) * root.p; Behavior on opacity { enabled: root.p === 1; Anim { type: Anim.Effects } } }
                        }
                        Rectangle {
                            anchors { fill: parent; margins: -5 }
                            radius: 23
                            color: "transparent"
                            border { width: 3; color: Theme.accent }
                            opacity: (card.chosen || drop.containsDrag ? 1 : 0) * Math.max(0, root.p * 3 - 2)
                            scale: card.chosen || drop.containsDrag ? 1 : 0.96
                            Behavior on scale { Anim { type: Anim.FastSpatial } }
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onPositionChanged: mouse => root.hover(card.modelData, mapToItem(null, mouse.x, mouse.y))
                            onClicked: root.go(card.modelData)
                        }
                        DropArea {
                            id: drop
                            anchors.fill: parent
                            onDropped: ev => { if (ev.source.client.workspace?.id !== card.modelData) root.send(ev.source.client, card.modelData); }
                        }
                        Label {
                            anchors.centerIn: parent
                            visible: card.tops.length === 0
                            text: "Empty"
                            color: Theme.text
                            opacity: 0.6 * root.p
                        }

                        Repeater {
                            model: ScriptModel { values: card.tops }
                            Item {
                                id: box
                                required property var modelData
                                readonly property var client: modelData
                                readonly property var info: client.lastIpcObject
                                readonly property real homeX: (info.at[0] - (card.mon?.x ?? 0)) * card.k
                                readonly property real homeY: (info.at[1] - (card.mon?.y ?? 0)) * card.k
                                readonly property bool held: grab.drag.active
                                width: info.size[0] * card.k; height: info.size[1] * card.k
                                z: held ? 1000 : (info.fullscreen ? 500 : info.floating ? 300 : 100) - (info.focusHistoryID ?? 0)
                                // back to its place unless it is being dragged
                                Binding on x { when: !box.held; value: box.homeX; restoreMode: Binding.RestoreNone }
                                Binding on y { when: !box.held; value: box.homeY; restoreMode: Binding.RestoreNone }
                                Behavior on x { enabled: root.p === 1 && !box.held; Anim {} }
                                Behavior on y { enabled: root.p === 1 && !box.held; Anim {} }
                                scale: held ? 0.7 : grab.containsMouse && root.p === 1 ? 1.03 : 1
                                Behavior on scale { Anim { type: Anim.FastSpatial } }
                                onHeldChanged: card.holding = held
                                Drag.active: held
                                Drag.source: box
                                Drag.hotSpot: Qt.point(width / 2, height / 2)

                                ClippingRectangle {
                                    anchors.fill: parent
                                    radius: 10 * Math.max(card.k, 0.5)
                                    color: Theme.surface
                                    // shown until the picture is there
                                    IconImage {
                                        anchors.centerIn: parent
                                        visible: !view.hasContent
                                        implicitSize: Math.min(48, parent.height * 0.5)
                                        source: badge.source
                                    }
                                    Preview {
                                        id: view
                                        anchors.fill: parent
                                        window: box.client.wayland
                                    }
                                }
                                // name of the app, so small previews stay readable
                                Rectangle {
                                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 8 }
                                    width: Math.min(tag.implicitWidth + 14, parent.width - 8); height: 26; radius: 13
                                    color: Qt.alpha(Theme.base, 0.88)
                                    opacity: Math.max(0, root.p * 3 - 2)
                                    clip: true
                                    Row {
                                        id: tag
                                        x: 6
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 6
                                        IconImage {
                                            id: badge
                                            anchors.verticalCenter: parent.verticalCenter
                                            implicitSize: 18
                                            source: Quickshell.iconPath(DesktopEntries.heuristicLookup(box.info.class ?? "")?.icon ?? "", "application-x-executable")
                                        }
                                        Label {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: DesktopEntries.heuristicLookup(box.info.class ?? "")?.name || box.info.class || box.client.title
                                            font.pixelSize: Theme.px(12)
                                        }
                                    }
                                }
                                MouseArea {
                                    id: grab
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    drag { target: box; threshold: 8 }
                                    onPositionChanged: mouse => { if (!drag.active) root.hover(card.modelData, mapToItem(null, mouse.x, mouse.y)); }
                                    onReleased: if (drag.active) box.Drag.drop()
                                    onClicked: root.pick(box.client)
                                }
                            }
                        }

                        Label {
                            y: parent.height + 9
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: card.modelData < 0 ? "Scratchpad" : card.modelData
                            bold: card.active
                            color: card.active ? Theme.accent : Theme.variant
                            font.pixelSize: Theme.px(14)
                            opacity: Math.max(0, root.p * 3 - 2)
                        }
                    }
                }
            }
            Component.onCompleted: stage.forceActiveFocus()
        }
    }
}
