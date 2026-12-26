import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.config
import qs.components
import qs.services
import qs.modules.settings

// Lies over the Android of Ararya Emulator while you play: keys, mouse and gamepad become fingers (scripts/pads.py), and the places can be moved here
PanelWindow {
    id: win
    property var st: ({ win: null, pads: [], wide: false })
    property var layouts: []
    property string at: ""                 // the layout in use
    property var items: []                 // its buttons, as they are shown
    property bool ready: false
    property bool locked: false            // the mouse is caught and turns the view
    property bool editing: false
    property bool changed: false
    property int hints: 2                  // 0 none, 1 faint, 2 clear
    property int picked: -1
    property string ear: ""                // what is waiting for a key: key, 0 to 3 for the four of a stick, pad
    property var held: ({})
    readonly property var g: st.win ?? ({ x: 0, y: 0, w: 1, h: 1, screen: "", seen: false })
    readonly property var layout: layouts.find(l => l.id === at) ?? ({ id: "", name: "", wide: true, items: [], own: false, changed: false })
    readonly property var one: items[picked] ?? null
    // held the other way than the layout is for, so this is no game: the keys type, and nothing is in the way
    readonly property bool typing: !editing && layout.wide !== st.wide
    onTypingChanged: { held = ({}); bar.show(); }
    readonly property bool look: items.some(i => i.kind === "look")

    screen: Quickshell.screens.find(s => s.name === g.screen) ?? Quickshell.screens[0]
    visible: ready && !!st.win && g.seen
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "ararya-pads"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: Region { item: glass; Region { item: panel } }
    onVisibleChanged: if (visible) { room.forceActiveFocus(); bar.show(); } else held = ({})

    function send(o) { if (play.running) play.write(JSON.stringify(o) + "\n"); }
    function say(words) { Quickshell.execDetached(["notify-send", "-a", "Ararya Emulator", Shell.pads, words]); }
    function leave() { Shell.pads = ""; }
    function load() { items = JSON.parse(JSON.stringify(layout.items)); picked = -1; changed = false; }
    function use(id) { if (id === at) return; editing = false; send({ layout: id }); }
    function edit(on) { editing = on; ear = ""; picked = -1; held = ({}); send({ rest: on }); if (!on) { if (changed) load(); room.forceActiveFocus(); } }
    function set(o) { const l = items.slice(); l[picked] = Object.assign({}, l[picked], o); items = l; changed = true; }
    function add(kind) {
        const n = { kind: kind, x: 0.5, y: 0.5, key: "", pad: "", name: "" };
        if (kind === "stick") Object.assign(n, { r: 0.09, keys: ["W", "A", "S", "D"], pad: "left" });
        if (kind === "aim") n.r = 0.1;
        if (kind === "look") Object.assign(n, { speed: 1, key: "F1", pad: "right" });
        if (kind === "swipe") Object.assign(n, { dx: 0, dy: -0.22 });
        if (kind === "key") n.send = "GoBack";
        items = [...items, n]; picked = items.length - 1; changed = true;
        ear = kind === "tap" || kind === "swipe" || kind === "aim" ? "key" : "";
    }
    function drop() { items = items.filter((x, i) => i !== picked); picked = -1; changed = true; }
    property string after: ""              // the layout to go on with once it is kept
    function keep(fresh) {
        const d = { id: layout.id, name: layout.name, note: layout.note, wide: st.wide, items: items };
        if (fresh) { let n = 2; while (layouts.some(l => l.name === `${layout.name} ${n}`)) n++; d.name = `${layout.name} ${n}`; d.id = d.name; }
        after = "?"; keeper.command = ["python3", "-I", script, "save", JSON.stringify(d)]; keeper.running = true;
    }
    function reset() { after = at; keeper.command = ["python3", "-I", script, "remove", at]; keeper.running = true; }
    readonly property string script: Quickshell.shellPath("scripts/pads.py")
    Process { id: keeper; stdout: StdioCollector { onStreamFinished: { try { const r = JSON.parse(text); if (r.error) win.say(r.error); else { if (r.id) win.after = r.id; win.changed = false; list.running = true; } } catch (e) {} } } }
    Process { id: list; running: true; command: ["python3", "-I", win.script, "list"]; stdout: StdioCollector { onStreamFinished: { try { win.layouts = JSON.parse(text).layouts; if (win.after) { win.editing = false; win.send({ rest: false }); win.send({ layout: win.after }); win.after = ""; } win.load(); } catch (e) {} } } }
    Process {
        id: play
        running: true; stdinEnabled: true
        command: ["setpriv", "--pdeathsig", "TERM", "python3", "-I", win.script, "play", Shell.pads]
        stdout: SplitParser { onRead: line => {
            let m; try { m = JSON.parse(line); } catch (e) { return; }
            if (m.error) { win.say(m.error); return; }
            if (m.ready) win.ready = true;
            if (m.layout) { win.at = m.layout; win.load(); }
            if (m.locked !== undefined) { win.locked = m.locked; mouse.jump = m.locked; mouse.sure = false; }
            if (m.win !== undefined) win.st = m;
            if (m.pad) { if (win.ear === "pad" && m.on) { win.set({ pad: m.pad }); win.ear = ""; } else win.mark("pad " + m.pad, m.on); }
        } }
        onExited: win.leave()
    }

    // where a key sits on the board, so Shift and other languages change nothing
    readonly property var board: { const m = {}; const row = (at, l) => l.forEach((k, i) => m[at + i] = k);
        row(10, ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "=", "Backspace", "Tab", "Q", "W", "E", "R", "T", "Y", "U", "I", "O", "P", "[", "]", "Enter", "Ctrl", "A", "S", "D", "F", "G", "H", "J", "K", "L", ";", "'", "`", "Shift", "\\", "Z", "X", "C", "V", "B", "N", "M", ",", ".", "/", "Shift R", "Num *", "Alt", "Space", "Caps", "F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8", "F9", "F10"]);
        row(79, ["Num 7", "Num 8", "Num 9", "Num -", "Num 4", "Num 5", "Num 6", "Num +", "Num 1", "Num 2", "Num 3", "Num 0", "Num ."]); row(110, ["Home", "Up", "PgUp", "Left", "Right", "End", "Down", "PgDn", "Insert", "Delete"]);
        m[9] = "Esc"; m[95] = "F11"; m[96] = "F12"; m[104] = "Num Enter"; m[105] = "Ctrl R"; m[106] = "Num /"; m[108] = "Alt R"; return m; }
    function mark(k, on) { const h = Object.assign({}, held); h[k] = on; held = h; }
    function key(name, on) {
        if (ear && editing) { if (on && ear !== "pad") { if (ear === "key") set({ key: name }); else { const k = one.keys.slice(); k[parseInt(ear)] = name; set({ keys: k }); } ear = ""; } return; }
        if (editing) return;
        if (typing) { if (on && name === "Mouse right") send({ b: "GoBack" }); return; }
        mark(name, on); send({ k: name, d: on ? 1 : 0 });
    }

    // the glass of the phone
    Item {
        id: glass
        x: win.g.x; y: win.g.y; width: win.g.w; height: win.g.h
        FocusScope {
            id: room
            anchors.fill: parent; focus: true
            Keys.onPressed: ev => {
                ev.accepted = true; const n = win.board[ev.nativeScanCode];
                if (win.typing && !["F9", "F10", "F12"].includes(n)) {
                    const to = ({ [Qt.Key_Escape]: "GoBack", [Qt.Key_Return]: "Enter", [Qt.Key_Enter]: "Enter", [Qt.Key_Backspace]: "Backspace", [Qt.Key_Delete]: "Delete", [Qt.Key_Tab]: "Tab", [Qt.Key_Up]: "ArrowUp", [Qt.Key_Down]: "ArrowDown", [Qt.Key_Left]: "ArrowLeft", [Qt.Key_Right]: "ArrowRight", [Qt.Key_Home]: "GoHome" })[ev.key];
                    if (to) win.send({ b: to }); else if (ev.text && !(ev.modifiers & Qt.ControlModifier)) win.send({ t: ev.text });
                    return;
                }
                if (!n || ev.isAutoRepeat) return;
                if (n === "F12") win.leave(); else if (n === "F10") win.edit(!win.editing); else if (n === "F9") { win.hints = (win.hints + 2) % 3; bar.show(); }
                else win.key(n, true);
            }
            Keys.onReleased: ev => { ev.accepted = true; const n = win.board[ev.nativeScanCode]; if (n && !ev.isAutoRepeat && !["F9", "F10", "F12"].includes(n)) win.key(n, false); }
        }
        Rectangle { anchors.fill: parent; color: Qt.alpha(Theme.base, 0.55); visible: opacity > 0; opacity: win.editing ? 1 : 0; Behavior on opacity { Anim { type: Anim.Effects } } }
        MouseArea {
            id: mouse
            anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.AllButtons
            cursorShape: win.locked ? Qt.BlankCursor : Qt.ArrowCursor
            property real lx; property real ly
            property bool jump: false       // the cursor is on its way to the middle
            property bool sure: false       // lx and ly count
            readonly property var names: ({ [Qt.LeftButton]: "Mouse left", [Qt.RightButton]: "Mouse right", [Qt.MiddleButton]: "Mouse middle", [Qt.BackButton]: "Mouse back", [Qt.ForwardButton]: "Mouse forward" })
            function place(ev, more) { return Object.assign({ at: [ev.x / width, ev.y / height] }, more ?? {}); }
            onPositionChanged: ev => {
                if (win.editing) return;
                if (!win.locked) { win.send(place(ev, pressedButtons & Qt.LeftButton ? { d: 1 } : {})); if (ev.y < 46) bar.show(); return; }
                // the way back to the middle comes together with the next move of the mouse, and is not a move of its own
                const cx = width / 2, cy = height / 2, far = Math.hypot(ev.x - cx, ev.y - cy);
                if (jump && far < (sure ? Math.hypot(ev.x - lx, ev.y - ly) : width * 0.1)) { jump = false; sure = true; lx = cx; ly = cy; }
                if (sure) win.send({ m: [(ev.x - lx) / width, (ev.y - ly) / height] });
                sure = true; lx = ev.x; ly = ev.y;
                if (!jump && (Math.abs(lx - width / 2) > width * 0.2 || Math.abs(ly - height / 2) > height * 0.2)) { jump = true; win.send({ middle: 1 }); }
            }
            onPressed: ev => {
                if (win.editing) { win.picked = -1; win.ear = ""; room.forceActiveFocus(); return; }
                const n = names[ev.button]; if (win.locked || n !== "Mouse left") win.key(n, true); else win.send(place(ev, { d: 1 }));
            }
            onReleased: ev => { if (win.editing) return; const n = names[ev.button]; if (win.locked || n !== "Mouse left" || win.held[n]) win.key(n, false); if (n === "Mouse left") win.send(place(ev, { d: 0 })); }
            onWheel: ev => { if (win.editing) return; const n = ev.angleDelta.y > 0 ? "Wheel up" : "Wheel down"; if (win.typing || !win.items.some(i => i.key === n)) { win.send({ w: ev.angleDelta.y }); return; } win.key(n, true); tick.createObject(mouse, { name: n }); }
            Component { id: tick; Timer { property string name; running: true; interval: 40; onTriggered: { win.key(name, false); destroy(); } } }
        }

        // what sits where
        Repeater {
            model: win.items.length
            Item {
                id: spot
                required property int index
                readonly property var it: win.items[index] ?? ({ kind: "tap", x: 0, y: 0, key: "", pad: "", name: "" })
                readonly property bool big: it.kind === "stick" || it.kind === "aim" && win.editing
                readonly property bool on: it.kind === "stick" ? it.keys.some(k => win.held[k]) : !!win.held[it.key] || !!win.held["pad " + it.pad]
                readonly property bool mine: win.picked === index && win.editing
                readonly property bool gamepad: win.st.pads.length > 0
                readonly property string word: { const k = gamepad && it.pad ? it.pad : it.key; return ({ "Mouse left": "LMB", "Mouse right": "RMB", "Mouse middle": "MMB", Up: "\u2191", Down: "\u2193", Left: "\u2190", Right: "\u2192", left: "L", right: "R", Backspace: "\u232b" })[k] ?? (k || "?"); }
                width: big ? it.r * 2 * glass.width : 44; height: width
                x: it.x * glass.width - width / 2; y: it.y * glass.height - height / 2
                opacity: win.editing ? 1 : win.typing ? 0 : win.locked && it.kind === "look" ? 0 : [0, 0.4, 0.85][win.hints]; visible: opacity > 0
                Behavior on opacity { Anim { type: Anim.Effects } }
                Rectangle {
                    anchors.fill: parent; radius: width / 2; color: spot.big ? Qt.alpha(Theme.base, 0.28) : spot.on ? Theme.accent : Qt.alpha(Theme.base, 0.72)
                    border { width: spot.mine ? 3 : 1.5; color: spot.mine || spot.on ? Theme.accent : Qt.alpha(Theme.text, 0.55) }
                }
                Label { visible: !spot.big && !sign.visible; anchors.centerIn: parent; text: spot.word; bold: true; color: spot.on ? Theme.accentText : Theme.text; font.pixelSize: Theme.px(spot.word.length > 3 ? 10 : spot.word.length > 1 ? 12 : 16) }
                Icon { id: sign; visible: !spot.big && (spot.it.kind === "look" || spot.it.kind === "swipe" && win.editing); anchors.centerIn: parent; text: spot.it.kind === "look" ? "visibility" : Math.abs(spot.it.dx) > Math.abs(spot.it.dy) ? (spot.it.dx > 0 ? "swipe_right" : "swipe_left") : spot.it.dy > 0 ? "swipe_down" : "swipe_up"; size: 22; color: spot.on ? Theme.accentText : Theme.text }
                Repeater {
                    model: spot.it.kind === "stick" ? 4 : 0
                    Rectangle {
                        required property int index
                        readonly property bool on: !!win.held[spot.it.keys[index]]
                        width: 32; height: 32; radius: 16; color: on ? Theme.accent : Qt.alpha(Theme.base, 0.72)
                        x: spot.width / 2 - 16 + [0, -1, 0, 1][index] * (spot.width / 2 - 18); y: spot.height / 2 - 16 + [-1, 0, 1, 0][index] * (spot.height / 2 - 18)
                        Label { anchors.centerIn: parent; text: ({ Up: "\u2191", Down: "\u2193", Left: "\u2190", Right: "\u2192" })[spot.it.keys[parent.index]] ?? spot.it.keys[parent.index]; bold: true; color: parent.on ? Theme.accentText : Theme.text; font.pixelSize: Theme.px(13) }
                    }
                }
                Label { visible: win.editing && spot.it.name !== ""; anchors { top: parent.bottom; topMargin: 2; horizontalCenter: parent.horizontalCenter } text: spot.it.name; font.pixelSize: Theme.px(11) }
                MouseArea {
                    enabled: win.editing; anchors.fill: parent; cursorShape: Qt.SizeAllCursor
                    property point from
                    onPressed: ev => { win.picked = spot.index; win.ear = ""; from = Qt.point(ev.x, ev.y); room.forceActiveFocus(); }
                    onPositionChanged: ev => { if (pressed) win.set({ x: Math.max(0.01, Math.min(0.99, win.one.x + (ev.x - from.x) / glass.width)), y: Math.max(0.01, Math.min(0.99, win.one.y + (ev.y - from.y) / glass.height)) }); }
                }
            }
        }

        // the bar at the top, away while you play
        Rectangle {
            id: bar
            property bool up: true
            function show() { up = true; rest.restart(); }
            anchors.horizontalCenter: parent.horizontalCenter
            y: up || win.editing ? 10 : -height - 4; width: tools.width + 20; height: 46; radius: 23; color: Theme.base; border { width: 1; color: Theme.line }
            visible: y > -height; Behavior on y { Anim {} }
            HoverHandler { id: over; onHoveredChanged: if (hovered) bar.show() }
            Timer { id: rest; interval: 4500; onTriggered: if (over.hovered) restart(); else bar.up = false }
            Row {
                id: tools
                anchors.centerIn: parent; spacing: 6
                Icon { anchors.verticalCenter: parent.verticalCenter; leftPadding: 8; text: win.st.pads.length ? "stadia_controller" : "keyboard"; size: 20; color: Theme.accent }
                Label { anchors.verticalCenter: parent.verticalCenter; visible: glass.width > 600 || !win.typing; width: Math.min(implicitWidth, 150); elide: Text.ElideRight; text: win.layout.name; bold: true }
                Btn { anchors.verticalCenter: parent.verticalCenter; visible: win.layouts.length > 1 && !win.editing; icon: "swap_horiz"; word: glass.width > 600 ? "Next" : ""; onClicked: { const i = win.layouts.findIndex(l => l.id === win.at); win.use(win.layouts[(i + 1) % win.layouts.length].id); bar.show(); } }
                Btn { anchors.verticalCenter: parent.verticalCenter; visible: win.typing; main: true; icon: "screen_rotation"; word: "Turn the phone"; onClicked: win.send({ turn: 1 }) }
                Btn { anchors.verticalCenter: parent.verticalCenter; visible: !win.editing; icon: "edit"; word: glass.width > 600 ? "Edit  F10" : "F10"; onClicked: win.edit(true) }
                Btn { anchors.verticalCenter: parent.verticalCenter; visible: win.editing; main: win.changed; icon: "check"; word: win.changed ? "Keep" : "Done"; onClicked: if (win.changed) win.keep(false); else win.edit(false) }
                Btn { anchors.verticalCenter: parent.verticalCenter; visible: win.editing && win.changed; word: "As a new one"; onClicked: win.keep(true) }
                Btn { anchors.verticalCenter: parent.verticalCenter; visible: win.editing && win.changed; word: "Undo"; onClicked: win.edit(false) }
                Btn { anchors.verticalCenter: parent.verticalCenter; visible: win.editing && !win.changed && win.layout.changed; icon: "history"; word: "As it came"; onClicked: win.reset() }
                Btn { anchors.verticalCenter: parent.verticalCenter; visible: !win.editing; icon: "close"; word: glass.width > 600 ? "Leave  F12" : "F12"; onClicked: win.leave() }
            }
        }
        Rectangle {
            visible: (win.look || win.typing) && !win.editing && bar.up && !win.locked; anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 64 } width: tip.width + 28; height: 32; radius: 16; color: Theme.base
            Label { id: tip; anchors.centerIn: parent; font.pixelSize: Theme.px(12); text: win.typing ? "Your keys type here. They play when you turn the phone" : (win.items.find(i => i.kind === "look")?.key || "F1") + " catches the mouse to look around, and lets it go again" }
        }
    }

    // what the picked button does
    Rectangle {
        id: panel
        readonly property bool west: (win.one?.x ?? 0) > 0.5
        visible: win.editing
        // beside the phone where there is room, else on the side the picked button is not on
        readonly property bool beside: glass.x + glass.width + width + 24 < win.width
        x: beside ? glass.x + glass.width + 14 : glass.x + (!win.one ? (glass.width - width) / 2 : west ? 16 : glass.width - width - 16); y: glass.y + Math.max(66, (glass.height - height) / 2); width: 300; height: inside.height + 32; radius: 26; color: Theme.base; border { width: 1; color: Theme.line }
        Behavior on x { Anim {} }
        MouseArea { anchors.fill: parent; onClicked: room.forceActiveFocus() }
        Column {
            id: inside
            x: 18; y: 16; width: parent.width - 36; spacing: 12
            // nothing picked: what can be added
            Label { visible: !win.one; width: parent.width; wrapMode: Text.WordWrap; text: "Drag a button to where the game has it, or add one"; color: Theme.variant }
            Flow {
                visible: !win.one; width: parent.width; spacing: 8
                Repeater {
                    model: [["tap", "radio_button_checked", "Button"], ["stick", "gamepad", "Walk"], ["look", "visibility", "Look"], ["aim", "my_location", "Aimed skill"], ["swipe", "swipe_up", "Swipe"], ["key", "arrow_back", "Back or Home"]]
                    Btn { required property var modelData; icon: modelData[1]; word: modelData[2]; onClicked: win.add(modelData[0]) }
                }
            }
            Field { visible: !!win.one; width: parent.width; hint: "Name"; value: win.one?.name ?? ""; onTextChanged: if (win.one && input.activeFocus && text !== win.one.name) win.set({ name: text }) }
            component Ask: Item {
                id: ask
                property string title
                property string word
                property string id_
                width: inside.width; height: 36
                Label { anchors.verticalCenter: parent.verticalCenter; text: ask.title }
                Btn { anchors { right: parent.right; verticalCenter: parent.verticalCenter } main: win.ear === ask.id_; word: win.ear === ask.id_ ? (ask.id_ === "pad" ? "Press on the gamepad" : "Press a key") : ask.word || "None"; onClicked: { win.ear = win.ear === ask.id_ ? "" : ask.id_; room.forceActiveFocus(); } }
            }
            Ask { visible: !!win.one && win.one.kind !== "stick"; title: win.one?.kind === "look" ? "Catches the mouse" : "Key"; id_: "key"; word: win.one?.key ?? "" }
            Row {
                visible: !!win.one && win.one.kind !== "look"; spacing: 6
                Repeater { model: win.one?.kind === "stick" ? [] : ["Mouse left", "Mouse right", "Mouse middle"]; Btn { required property string modelData; main: win.one?.key === modelData; icon: "mouse"; word: modelData.slice(6); onClicked: { win.ear = ""; win.set({ key: modelData }); } } }
            }
            Repeater { model: win.one?.kind === "stick" ? 4 : 0; Ask { required property int index; title: ["Up", "Left", "Down", "Right"][index]; id_: String(index); word: win.one?.keys?.[index] ?? "" } }
            Ask { visible: !!win.one && win.one.kind !== "stick" && win.one.kind !== "look"; title: "Gamepad"; id_: "pad"; word: win.one?.pad ?? "" }
            Item { visible: win.one?.kind === "stick" || win.one?.kind === "look"; width: parent.width; height: 36
                Label { anchors.verticalCenter: parent.verticalCenter; text: "Gamepad stick" }
                Row { anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: 6; Repeater { model: ["left", "right"]; Btn { required property string modelData; main: win.one?.pad === modelData; word: modelData === "left" ? "Left" : "Right"; onClicked: win.set({ pad: win.one.pad === modelData ? "" : modelData }) } } } }
            Item { visible: win.one?.r !== undefined; width: parent.width; height: 32
                Label { anchors.verticalCenter: parent.verticalCenter; text: "Size" }
                Slider { anchors { right: parent.right; verticalCenter: parent.verticalCenter } width: 180; value: ((win.one?.r ?? 0.09) - 0.03) / 0.17; onMoved: v => win.set({ r: 0.03 + v * 0.17 }); onScrolled: s => win.set({ r: Math.max(0.03, Math.min(0.2, win.one.r + s * 0.01)) }) } }
            Item { visible: win.one?.kind === "look"; width: parent.width; height: 32
                Label { anchors.verticalCenter: parent.verticalCenter; text: "Speed" }
                Slider { anchors { right: parent.right; verticalCenter: parent.verticalCenter } width: 180; value: ((win.one?.speed ?? 1) - 0.2) / 2.8; onMoved: v => win.set({ speed: 0.2 + v * 2.8 }); onScrolled: s => win.set({ speed: Math.max(0.2, Math.min(3, win.one.speed + s * 0.1)) }) } }
            Row { visible: win.one?.kind === "swipe"; spacing: 6
                Repeater { model: [["arrow_upward", 0, -0.22], ["arrow_downward", 0, 0.22], ["arrow_back", -0.25, 0], ["arrow_forward", 0.25, 0]]; Btn { required property var modelData; main: Math.sign(win.one?.dx ?? 0) === Math.sign(modelData[1]) && Math.sign(win.one?.dy ?? 0) === Math.sign(modelData[2]); icon: modelData[0]; word: ""; onClicked: win.set({ dx: modelData[1], dy: modelData[2] }) } } }
            Row { visible: win.one?.kind === "key"; spacing: 6
                Repeater { model: [["GoBack", "Back"], ["GoHome", "Home"], ["AppSwitch", "Apps"]]; Btn { required property var modelData; main: win.one?.send === modelData[0]; word: modelData[1]; onClicked: win.set({ send: modelData[0] }) } } }
            Btn { visible: !!win.one; icon: "delete"; word: "Take it away"; onClicked: win.drop() }
        }
    }
}
