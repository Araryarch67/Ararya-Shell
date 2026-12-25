import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services

// Every workspace with live previews of its windows (SUPER + Tab).
// The workspace in use shrinks into its place, and the chosen one grows back out of it.
// Those with windows are large, the empty ones wait in a row below. Typing looks for a window.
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

    // the large ones: with windows, and the one you came from
    property int home: 1
    readonly property var full: ids.filter(id => id === home || (Hyprland.workspaces.values.find(w => w.id === id)?.toplevels.values.length ?? 0) > 0)
    readonly property var bare: ids.filter(id => !full.includes(id))

    // ---- windows
    function known(top) { return DefaultApps.entry(top.lastIpcObject?.class ?? ""); }
    function game(top) { return /^steam_app_(\d+)$/.exec(top.lastIpcObject?.class ?? "")?.[1] ?? ""; }
    function called(top) { return game(top) && top.title ? top.title.trim() : known(top)?.name || top.lastIpcObject?.class || top.title || "Window"; }
    function face(top) { return Quickshell.iconPath(game(top) ? "steam_icon_" + game(top) : known(top)?.icon ?? "", "application-x-executable"); }
    readonly property var tops: ids.reduce((all, id) => all.concat((Hyprland.workspaces.values.find(w => w.id === id)?.toplevels.values ?? []).filter(t => t.lastIpcObject?.size)), [])
    property string find: ""
    property int nth: 0
    readonly property var hits: { const q = find.trim().toLowerCase(); return q === "" ? [] : tops.filter(t => `${called(t)} ${t.title} ${t.lastIpcObject?.class ?? ""}`.toLowerCase().includes(q)); }
    readonly property var hit: hits.length ? hits[nth % hits.length] : null
    onHitChanged: if (hit?.workspace) selected = hit.workspace.id
    function type(text) { find = text; nth = 0; }
    function shut(top) { Hyprland.dispatch(`hl.dsp.window.close({ window = "address:0x${top.address}" })`); settle.restart(); }

    function show() {
        if (open) return;
        Shell.close();
        out.stop();
        Hyprland.refreshMonitors();
        Hyprland.refreshWorkspaces();
        Hyprland.refreshToplevels();
        selected = target = home = Hyprland.focusedWorkspace?.id ?? 1;
        type("");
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
        NumberAnimation { target: root; property: "p"; to: 1; duration: 620 * Config.speed; easing { type: Easing.BezierSpline; bezierCurve: [0.3, 0, 0.1, 1, 1, 1] } }
    }
    SequentialAnimation {
        id: out
        NumberAnimation { target: root; property: "p"; to: 0; duration: 460 * Config.speed; easing { type: Easing.BezierSpline; bezierCurve: [0.3, 0, 0.1, 1, 1, 1] } }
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

            readonly property int gap: 32
            readonly property int caption: 48
            readonly property int head: 104          // clock, search and music
            readonly property int foot: 58           // what the keys do
            readonly property real shape: height / width
            // the row of empty ones
            readonly property int bares: root.bare.length
            readonly property real bareH: bares ? Math.min(height * 0.12, (width - 160 - 16 * (bares - 1)) / bares * shape) : 0
            readonly property real bareW: bareH / shape
            readonly property real room: height - head - foot - (bares ? bareH + 28 : 0)
            // the large ones, in as many columns as make them largest
            readonly property int fulls: Math.max(1, root.full.length)
            function fit(c) { const r = Math.ceil(fulls / c); return Math.min((width - 160 - gap * (c - 1)) / c, ((room - gap * (r - 1)) / r - caption) / shape, width * 0.62); }
            readonly property int cols: { let best = 1; for (let c = 2; c <= fulls; c++) if (fit(c) > fit(best) + 1) best = c; return best; }
            readonly property int rows: Math.ceil(fulls / cols)
            readonly property real cardW: fit(cols)
            readonly property real cardH: cardW * shape
            function spot(id) {
                const b = root.bare.indexOf(id);
                if (b >= 0) return Qt.rect((width - bares * bareW - (bares - 1) * 16) / 2 + b * (bareW + 16), height - foot - bareH, bareW, bareH);
                const i = Math.max(0, root.full.indexOf(id)), row = Math.floor(i / cols), inRow = row === rows - 1 ? fulls - row * cols : cols;
                const wide = inRow * cardW + (inRow - 1) * gap, high = rows * (cardH + caption) + (rows - 1) * gap;
                return Qt.rect((width - wide) / 2 + (i % cols) * (cardW + gap), head + (room - high) / 2 + row * (cardH + caption + gap), cardW, cardH);
            }
            readonly property rect aim: spot(root.target)
            // the nearest card in a direction
            function beside(dx, dy) {
                const me = spot(root.selected), mx = me.x + me.width / 2, my = me.y + me.height / 2;
                let best = root.selected, least = 1e9;
                for (const id of root.ids) {
                    const r = spot(id), x = r.x + r.width / 2 - mx, y = r.y + r.height / 2 - my;
                    const along = x * dx + y * dy, off = Math.abs(x * dy) + Math.abs(y * dx);
                    if (along < 8 || dx && off > me.height / 2) continue;
                    const far = along + off * (dx ? 2 : 0.3);
                    if (far < least) { least = far; best = id; }
                }
                root.selected = best;
            }

            Rectangle {
                anchors.fill: parent
                color: Theme.base
                opacity: Math.min(1, root.p * 3)
                // the wallpaper, far out of focus
                Image {
                    anchors { fill: parent; margins: -60 }
                    source: Wallpapers.url(Wallpapers.small(Wallpapers.current))
                    sourceSize: Qt.size(480, 300)
                    fillMode: Image.PreserveAspectCrop
                    opacity: 0.65
                    layer.enabled: true
                    layer.effect: MultiEffect { blurEnabled: true; blurMax: 64; blur: 1; saturation: 0.15 }
                }
                Rectangle { anchors.fill: parent; gradient: Gradient { GradientStop { position: 0; color: Qt.alpha(Theme.base, 0.6) } GradientStop { position: 0.4; color: Qt.alpha(Theme.base, 0.1) } GradientStop { position: 1; color: Qt.alpha(Theme.base, 0.7) } } }
                MouseArea { anchors.fill: parent; onClicked: root.hide() }
            }
            Head {
                find: root.find; hits: root.hits.length; windows: root.tops.length; busy: root.full.length
                readonly property real t: Math.max(0, root.p * 2 - 1)
                width: win.width; height: win.head
                opacity: t; y: -24 * (1 - t)
                onWipe: root.type("")
            }
            Row {
                readonly property real t: Math.max(0, root.p * 2 - 1)
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 17 - 16 * (1 - t) }
                opacity: t
                spacing: 20
                Repeater {
                    model: root.find ? [["Enter", "Open"], ["Tab", "Next one"], ["Esc", "Clear"]] : [["Enter", "Open"], ["1 - 9", "Go to"], ["Drag", "Move a window"], ["Middle click", "Close a window"], ["Esc", "Back"]]
                    Row {
                        id: hint
                        required property var modelData
                        spacing: 8
                        Rectangle { width: key.implicitWidth + 16; height: 24; radius: 8; color: Qt.alpha(Theme.card, 0.9); Label { id: key; anchors.centerIn: parent; text: hint.modelData[0]; font.pixelSize: Theme.px(11) } }
                        Label { anchors.verticalCenter: parent.verticalCenter; text: hint.modelData[1]; color: Theme.variant; font.pixelSize: Theme.px(12) }
                    }
                }
            }

            Item {
                id: stage
                focus: true
                width: win.width; height: win.height
                // from the chosen card filling the screen to the grid at its own size
                readonly property real far: win.width / win.aim.width
                readonly property real zoom: Math.pow(far, 1 - root.p)
                readonly property real t: far > 1 ? (zoom - 1) / (far - 1) : 0
                transform: [
                    Scale { xScale: stage.zoom; yScale: stage.zoom },
                    Translate { x: -win.aim.x * stage.far * stage.t; y: -win.aim.y * stage.far * stage.t }
                ]
                opacity: Math.min(1, root.p * 8 + 0.01)

                Keys.onPressed: ev => {
                    const at = root.ids.indexOf(root.selected), n = root.ids.length;
                    const step = d => { if (root.hits.length) root.nth = (root.nth + d + root.hits.length) % root.hits.length; else if (!root.find) root.selected = root.ids[(at + d + n) % n]; };
                    if (ev.key === Qt.Key_Escape) { if (root.find) root.type(""); else root.hide(); }
                    else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter || ev.key === Qt.Key_Space && !root.find) { if (root.hit) root.pick(root.hit); else if (!root.find) root.go(root.selected); }
                    else if (ev.key === Qt.Key_Tab) step(1);
                    else if (ev.key === Qt.Key_Backtab) step(-1);
                    else if (ev.key === Qt.Key_Right) { if (root.find) step(1); else win.beside(1, 0); }
                    else if (ev.key === Qt.Key_Left) { if (root.find) step(-1); else win.beside(-1, 0); }
                    else if (ev.key === Qt.Key_Down) { if (root.find) step(1); else win.beside(0, 1); }
                    else if (ev.key === Qt.Key_Up) { if (root.find) step(-1); else win.beside(0, -1); }
                    else if (ev.key === Qt.Key_Backspace) root.type(ev.modifiers & Qt.ControlModifier ? "" : root.find.slice(0, -1));
                    else if (!root.find && ev.key >= Qt.Key_0 && ev.key <= Qt.Key_9) root.go(ev.key === Qt.Key_0 ? 10 : ev.key - Qt.Key_0);
                    else if (ev.text.length && ev.text >= " " && ev.text !== "\x7f" && !(ev.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) root.type(root.find + ev.text);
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
                        readonly property rect at: win.spot(modelData)
                        readonly property bool bare: root.bare.includes(modelData)
                        // the monitor this workspace is on decides where its windows sit
                        readonly property var mon: ws?.monitor ?? root.monitor
                        readonly property var geo: mon?.lastIpcObject ?? ({})
                        readonly property bool turned: (geo.transform ?? 0) % 2 === 1
                        readonly property real monW: ((turned ? mon?.height : mon?.width) ?? win.width) / (mon?.scale || 1)
                        readonly property real monH: ((turned ? mon?.width : mon?.height) ?? win.height) / (mon?.scale || 1)
                        readonly property real k: Math.min(width / monW, height / monH)
                        readonly property var tops: (ws?.toplevels.values ?? []).filter(t => t.lastIpcObject?.size)
                        x: at.x; y: at.y
                        width: at.width; height: at.height
                        // they make room when a window moves to another one
                        Behavior on x { enabled: root.p === 1; Anim {} }
                        Behavior on y { enabled: root.p === 1; Anim {} }
                        Behavior on width { enabled: root.p === 1; Anim {} }
                        Behavior on height { enabled: root.p === 1; Anim {} }
                        // the lifted window stays above the other cards
                        z: holding ? 2 : (aimed && root.p < 1 ? 1 : 0)
                        property bool holding: false
                        // neighbours arrive a little later than the workspace in use
                        readonly property real late: aimed ? 1 : Math.max(0, Math.min(1, (root.p - 0.08 * Math.min(5, index) * (root.leaving ? 0 : 1)) * 1.7))
                        opacity: late
                        scale: 0.86 + 0.14 * late

                        RectangularShadow { anchors.fill: parent; radius: plate.radius; blur: 36; offset.y: 10; color: Qt.alpha("black", 0.45); visible: !card.bare; opacity: root.p }
                        ClippingRectangle {
                            id: plate
                            anchors.fill: parent
                            radius: (card.bare ? 14 : 20) * root.p
                            color: Theme.card
                            Image {
                                anchors.fill: parent
                                source: Wallpapers.url(Wallpapers.picture(Wallpapers.current))
                                sourceSize: Qt.size(1280, 800)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: false
                            }
                            Rectangle { anchors.fill: parent; color: "black"; opacity: (card.chosen || drop.containsDrag ? 0 : card.bare ? 0.5 : 0.25) * root.p; Behavior on opacity { enabled: root.p === 1; Anim { type: Anim.Effects } } }
                        }
                        Rectangle {
                            anchors { fill: parent; margins: -5 }
                            radius: plate.radius + 5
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
                        // an empty one: its number, or a plus while you carry a window
                        Rectangle {
                            anchors.centerIn: parent
                            visible: card.tops.length === 0
                            width: 40; height: 40; radius: 20
                            color: drop.containsDrag ? Theme.accent : Qt.alpha(Theme.base, 0.8)
                            opacity: Math.max(0, root.p * 3 - 2)
                            scale: drop.containsDrag ? 1.2 : 1
                            Behavior on scale { Anim { type: Anim.FastSpatial } }
                            Behavior on color { CAnim {} }
                            Icon { anchors.centerIn: parent; visible: drop.containsDrag; text: "add"; size: 22; color: Theme.accentText }
                            Label { anchors.centerIn: parent; visible: !drop.containsDrag; text: card.modelData; bold: true; font.pixelSize: Theme.px(15); color: card.active ? Theme.accent : Theme.text }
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
                                readonly property bool found: root.hits.includes(client)
                                readonly property bool here: root.hit === client
                                opacity: root.find && !found ? 0.18 : 1
                                Behavior on opacity { Anim { type: Anim.Effects } }
                                HoverHandler { id: near }
                                width: info.size[0] * card.k; height: info.size[1] * card.k
                                z: held ? 1000 : (info.fullscreen ? 500 : info.floating ? 300 : 100) - (info.focusHistoryID ?? 0)
                                // back to its place unless it is being dragged
                                Binding on x { when: !box.held; value: box.homeX; restoreMode: Binding.RestoreNone }
                                Binding on y { when: !box.held; value: box.homeY; restoreMode: Binding.RestoreNone }
                                Behavior on x { enabled: root.p === 1 && !box.held; Anim {} }
                                Behavior on y { enabled: root.p === 1 && !box.held; Anim {} }
                                // small while you carry it, around the place you hold
                                property real lift: held ? Math.min(0.7, 260 / width) : 1
                                Behavior on lift { Anim { type: Anim.FastSpatial } }
                                transform: Scale { origin.x: grab.at.x; origin.y: grab.at.y; xScale: box.lift; yScale: box.lift }
                                scale: held ? 1 : (near.hovered || here) && root.p === 1 ? 1.02 : 1
                                Behavior on scale { Anim { type: Anim.FastSpatial } }
                                onHeldChanged: card.holding = held
                                Drag.active: held
                                Drag.source: box
                                Drag.hotSpot: grab.at

                                Rectangle { anchors { fill: pane; margins: -3 } radius: pane.radius + 3; color: "transparent"; border { width: 3; color: Theme.accent } opacity: box.here ? 1 : 0; Behavior on opacity { Anim { type: Anim.Effects } } }
                                ClippingRectangle {
                                    id: pane
                                    anchors.fill: parent
                                    radius: 14 * Math.max(card.k, 0.5)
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
                                    width: Math.min(tag.implicitWidth + 16, parent.width - 8); height: 30; radius: 15
                                    visible: parent.height > 60
                                    color: Qt.alpha(Theme.base, 0.88)
                                    opacity: Math.max(0, root.p * 3 - 2)
                                    clip: true
                                    Row {
                                        id: tag
                                        x: box.width < 90 ? Math.max(0, (parent.width - 18) / 2) : 8
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 6
                                        IconImage {
                                            id: badge
                                            anchors.verticalCenter: parent.verticalCenter
                                            implicitSize: 18
                                            source: root.face(box.client)
                                        }
                                        Label {
                                            anchors.verticalCenter: parent.verticalCenter
                                            // the whole title of the one you point at
                                            text: near.hovered && box.client.title ? box.client.title : root.called(box.client)
                                            width: Math.min(Math.ceil(implicitWidth) + 2, box.width - 50); elide: Text.ElideRight
                                            font.pixelSize: Theme.px(12)
                                        }
                                    }
                                }
                                MouseArea {
                                    id: grab
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    property point at
                                    onPressed: mouse => at = Qt.point(mouse.x, mouse.y)
                                    drag { target: box; threshold: 8 }
                                    onPositionChanged: mouse => { if (!drag.active) root.hover(card.modelData, mapToItem(null, mouse.x, mouse.y)); }
                                    onReleased: if (drag.active) box.Drag.drop()
                                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                    onClicked: mouse => { if (mouse.button === Qt.MiddleButton) root.shut(box.client); else root.pick(box.client); }
                                }
                                Rectangle {
                                    anchors { right: parent.right; top: parent.top; margins: 8 }
                                    width: 32; height: 32; radius: 16
                                    visible: opacity > 0
                                    color: Qt.alpha(Theme.base, 0.9)
                                    opacity: near.hovered && !box.held && root.p === 1 ? 1 : 0
                                    scale: 0.7 + 0.3 * opacity
                                    Behavior on opacity { Anim { type: Anim.Effects } }
                                    Icon { anchors.centerIn: parent; text: "close"; size: 18 }
                                    StateLayer { onClicked: root.shut(box.client) }
                                }
                            }
                        }

                        // number, what it is about, and its apps
                        Item {
                            y: parent.height + 10
                            width: parent.width; height: 34
                            visible: !card.bare
                            opacity: Math.max(0, root.p * 3 - 2)
                            Rectangle {
                                id: number
                                width: Math.max(34, digits.implicitWidth + 22); height: 34; radius: card.active ? 11 : 17
                                color: card.active ? Theme.accent : Qt.alpha(Theme.card, 0.95)
                                Label { id: digits; anchors.centerIn: parent; text: card.modelData < 0 ? "Scratchpad" : card.modelData; bold: true; font.pixelSize: Theme.px(14); color: card.active ? Theme.accentText : Theme.text }
                            }
                            Label {
                                readonly property var first: [...card.tops].sort((a, b) => (a.lastIpcObject.focusHistoryID ?? 0) - (b.lastIpcObject.focusHistoryID ?? 0))[0] ?? null
                                anchors { left: number.right; leftMargin: 12; right: apps.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                                elide: Text.ElideRight
                                text: first ? first.title || root.called(first) : "Nothing open"
                                color: card.active ? Theme.text : Theme.variant
                                font.pixelSize: Theme.px(13)
                            }
                            Row {
                                id: apps
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                spacing: 6
                                Repeater {
                                    model: card.tops.slice(0, 5)
                                    IconImage { required property var modelData; implicitSize: 22; source: root.face(modelData) }
                                }
                                Label { anchors.verticalCenter: parent.verticalCenter; visible: card.tops.length > 5; text: `+${card.tops.length - 5}`; color: Theme.variant; font.pixelSize: Theme.px(12) }
                            }
                        }
                    }
                }
            }
            Component.onCompleted: stage.forceActiveFocus()
        }
    }
}
