import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.config
import qs.components
import qs.services
import qs.modules.overview as Over      // it has a Head of its own

// Everything about one window: what it is, how it stands, where it goes
Item {
    id: root
    readonly property int half: 372
    width: target ? half * 2 + 20 : half
    implicitHeight: Math.min(col.implicitHeight, Math.max(320, Screen.height - 140))
    readonly property string address: Shell.about
    readonly property var target: Hyprland.toplevels.values.find(t => t.address === address) ?? null
    readonly property var o: target?.lastIpcObject ?? ({})
    readonly property string app: o.class ?? ""
    readonly property var on: ({ floating: o.floating === true, full: (o.fullscreen & 2) > 0, max: (o.fullscreen ?? 0) === 1, pinned: o.pinned === true, group: (o.grouped ?? []).length > 0 })
    readonly property var mon: target?.monitor ?? null
    readonly property var screenBox: {
        const m = mon, r = m?.lastIpcObject?.reserved ?? [0, 0, 0, 0];
        if (!m) return Qt.rect(0, 0, 0, 0);
        const turned = (m.lastIpcObject?.transform ?? 0) % 2 === 1, w = (turned ? m.height : m.width) / m.scale, h = (turned ? m.width : m.height) / m.scale;
        return Qt.rect(m.x + r[0], m.y + r[1], w - r[0] - r[2], h - r[1] - r[3]);
    }
    property var props: ({})
    property var stat: null
    property bool sure: false

    function look() { Hyprland.refreshToplevels(); if (!about.running) about.running = true; }
    Component.onCompleted: { Hyprland.refreshMonitors(); look(); }
    Timer { interval: 1500; repeat: true; running: true; onTriggered: root.look() }
    Timer { id: soon; interval: 120; onTriggered: root.look() }
    readonly property string sel: `window = "address:0x${address}"`
    function act(what, more) { Hyprland.dispatch(`hl.dsp.window.${what}({ ${sel}${more ? ", " + more : ""} })`); soon.restart(); }
    function flip(what, now) { act(what, `action = "${now ? "unset" : "set"}"`); }
    function prop(name, value) { act("set_prop", `prop = "${name}", value = "${value}"`); const p = Object.assign({}, props); p[name] = String(value); props = p; }
    // a floating window on a part of the screen, 0 to 1
    function place(x, y, w, h) {
        const b = screenBox, g = 12; if (!b.width) return;
        if (o.fullscreen) act("fullscreen", 'action = "unset"');
        if (!on.floating) act("float", 'action = "set"');
        act("resize", `x = ${Math.round(b.width * w - g * 2)}, y = ${Math.round(b.height * h - g * 2)}, relative = false`);
        act("move", `x = ${Math.round(b.x + b.width * x + g)}, y = ${Math.round(b.y + b.height * y + g)}, relative = false`);
    }
    Process {
        id: about
        command: ["sh", "-c", `ps -o rss=,etimes=,comm= -p "$1"; for p in opacity no_screen_share idle_inhibit no_anim keep_aspect_ratio; do printf '%s=' "$p"; hyprctl getprop "address:0x$2" "$p" | head -1; done`, "sh", String(root.o.pid ?? 0), root.address]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = {}; let s = null;
                for (const l of text.split("\n")) {
                    const m = l.match(/^(\w+)=(.*)$/), t = l.trim().match(/^(\d+)\s+(\d+)\s+(.+)$/);
                    if (m) p[m[1]] = m[2].replace(/^\w+:\s*/, "").trim(); else if (t) s = { mem: t[1] / 1024, age: +t[2], name: t[3] };
                }
                if (!glass.held) root.props = p;
                root.stat = s;
            }
        }
    }
    function yes(name) { return /^(1|true)$/.test(props[name] ?? ""); }
    readonly property real see: { const v = parseFloat(props.opacity); return isNaN(v) ? 1 : v; }

    // the rule that opens this app the same way next time
    readonly property string pattern: "^(" + app.replace(/[.*+?^${}()|[\]\\]/g, "\\$&") + ")$"
    readonly property var kept: Hypr.items("window_rules").find(r => !r.base && r.spec.match?.class === pattern && r.spec.name === "From the bar: " + app) ?? null
    property string wrong: ""
    function keep() {
        if (kept) { Hypr.add("window_rules", kept.index, undefined); Hypr.save(true); return; }
        const s = { name: "From the bar: " + app, match: { class: pattern } }, ws = o.workspace;
        if (on.floating) { s.float = true; s.size = `${o.size[0]} ${o.size[1]}`; if (on.pinned) s.pin = true; } else s.tile = true;
        if (on.full) s.fullscreen = true; else if (on.max) s.maximize = true;
        if (ws) s.workspace = ws.id < 0 ? ws.name : String(ws.id);
        if (see < 0.995) s.opacity = `${see.toFixed(2)} override ${see.toFixed(2)} override`;
        if (yes("no_screen_share")) s.no_screen_share = true;
        if (/^(1|always)$/.test(props.idle_inhibit ?? "")) s.idle_inhibit = "always";
        Hypr.store({ kind: "window_rules" }, s, e => wrong = e);
    }

    component Tile: Rectangle {
        id: tile
        property string icon
        property string word
        property bool lit: false
        signal clicked()
        width: (parent.width - 16) / 3; height: 62; radius: lit ? 22 : 14
        color: lit ? Theme.accent : Theme.card
        opacity: enabled ? 1 : 0.4
        Behavior on radius { Anim { type: Anim.FastSpatial } }
        Behavior on color { CAnim {} }
        readonly property color fg: lit ? Theme.accentText : Theme.text
        Column {
            anchors.centerIn: parent; spacing: 3
            Icon { anchors.horizontalCenter: parent.horizontalCenter; text: tile.icon; size: 20; color: tile.fg; filled: tile.lit }
            Label { anchors.horizontalCenter: parent.horizontalCenter; text: tile.word; color: tile.fg; font.pixelSize: Theme.px(12) }
        }
        StateLayer { tint: tile.fg; onClicked: tile.clicked() }
    }
    component Fact: Row {
        property string name
        property string value
        visible: value !== ""
        width: parent.width; spacing: 10
        Label { width: 84; text: parent.name; color: Theme.dim; font.pixelSize: Theme.px(12) }
        Label { width: parent.width - 94; text: parent.value; elide: Text.ElideMiddle; color: Theme.variant; font.pixelSize: Theme.px(12) }
    }
    component Part: Rectangle {          // one of a connected group
        id: part
        property string icon
        property string word
        property int at
        property int of
        property bool lit: false
        signal clicked()
        width: (parent.width - (of - 1) * 3) / of; height: 38
        readonly property real inner: touch.pressed ? 5 : 8
        topLeftRadius: lit || at === 0 ? 19 : inner; bottomLeftRadius: topLeftRadius
        topRightRadius: lit || at === of - 1 ? 19 : inner; bottomRightRadius: topRightRadius
        color: lit ? Theme.accent : Theme.card
        Behavior on topLeftRadius { Anim { type: Anim.FastSpatial } }
        Behavior on topRightRadius { Anim { type: Anim.FastSpatial } }
        Behavior on color { CAnim {} }
        Icon { visible: part.icon !== ""; anchors.centerIn: parent; text: part.icon; size: 18; color: part.lit ? Theme.accentText : Theme.text }
        Label { visible: part.icon === ""; anchors.centerIn: parent; text: part.word; color: part.lit ? Theme.accentText : Theme.text; font.pixelSize: Theme.px(13) }
        StateLayer { id: touch; radius: 19; tint: part.lit ? Theme.accentText : Theme.text; onClicked: part.clicked() }
    }

    Flickable {
        anchors.fill: parent
        contentHeight: col.implicitHeight
        clip: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height
        Column {
            id: col
            width: root.width
            spacing: 8

            // nothing here: go to another window
            Head { visible: !root.target; title: "Desktop" }
            Label { visible: !root.target; width: parent.width; wrapMode: Text.Wrap; color: Theme.dim; text: Hyprland.toplevels.values.length ? "No window is active here. Go to one of these:" : "No windows are open." }
            Repeater {
                model: root.target ? [] : Hyprland.toplevels.values.slice(0, 9)
                Row2 {
                    required property var modelData
                    width: col.width; icon: "select_window"; title: modelData.title || modelData.lastIpcObject?.class || "Window"
                    note: "Workspace " + (modelData.workspace?.name ?? "?").replace("special:", "")
                    onClicked: { Hyprland.dispatch(`hl.dsp.focus({ window = "address:0x${modelData.address}" })`); Shell.close(); }
                }
            }

            Row {
                visible: !!root.target
                spacing: 20
                Column {
                    width: root.half; spacing: 8
                    Head { title: "Window"; IconButton { icon: "content_copy"; onClicked: Quickshell.clipboardText = `class: ${root.app}\ntitle: ${root.target.title}\nsize: ${root.o.size}\nposition: ${root.o.at}\npid: ${root.o.pid}\naddress: 0x${root.address}` } IconButton { icon: "tune"; onClicked: Shell.setUp("window_rules") } }
                    Rectangle {
                        width: parent.width; height: 224; radius: 20; color: Theme.card
                        Over.Preview {
                            id: live
                            anchors.centerIn: parent
                            readonly property real fit: sourceSize.width > 0 ? Math.min((parent.width - 20) / sourceSize.width, (parent.height - 20) / sourceSize.height) : 0
                            width: sourceSize.width * fit; height: sourceSize.height * fit
                            window: root.target?.wayland ?? null
                        }
                        Icon { visible: !live.hasContent; anchors.centerIn: parent; text: "web_asset"; size: 44; color: Theme.dim }
                    }
                    Rectangle {
                        width: parent.width; height: facts.implicitHeight + 28; radius: 20; color: Theme.card
                        Column {
                            id: facts
                            x: 16; y: 14; width: parent.width - 32; spacing: 5
                            Label { width: parent.width; elide: Text.ElideRight; text: root.target?.title || root.app || "Window"; bold: true; color: Theme.accent; font.pixelSize: Theme.px(15); bottomPadding: 3 }
                            Fact { name: "App"; value: root.app + (root.o.xwayland ? " (X11)" : " (Wayland)") }
                            Fact { name: "Place"; value: root.o.workspace ? `Workspace ${root.o.workspace.name.replace("special:magic", "scratchpad").replace("special:", "")}` + (root.mon ? `, ${root.mon.name}` : "") : "" }
                            Fact { name: "Size"; value: root.o.size ? `${root.o.size[0]} × ${root.o.size[1]}, at ${root.o.at[0]}, ${root.o.at[1]}` : "" }
                            Fact { name: "Process"; value: root.stat ? `${root.stat.name}, ${root.o.pid}` : "" }
                            Fact { name: "Memory"; value: root.stat ? (root.stat.mem > 1024 ? (root.stat.mem / 1024).toFixed(1) + " GB" : Math.round(root.stat.mem) + " MB") : "" }
                            Fact { name: "Running for"; value: { const a = root.stat?.age; return a === undefined ? "" : a < 60 ? "Less than a minute" : a < 3600 ? Math.floor(a / 60) + " min" : `${Math.floor(a / 3600)} h ${Math.floor(a % 3600 / 60)} min`; } }
                        }
                    }
                    Section { text: "Opacity" }
                    Level {
                        id: glass
                        property bool held: later.running
                        Timer { id: later; interval: 900 }
                        icon: "opacity"; value: root.see
                        function put(v) { v = Math.max(0.2, Math.min(1, v)).toFixed(2); later.restart(); for (const p of ["opacity", "opacity_inactive"]) { root.prop(p + "_override", 1); root.prop(p, v); } }
                        onMoved: v => put(v)
                        onScrolled: s => put(root.see + s * 0.05)
                    }
                    Row {
                        width: parent.width; spacing: 3; topPadding: 6
                        Part { at: 0; of: 2; word: "Close"; onClicked: { root.act("close"); Shell.close(); } }
                        Part {
                            at: 1; of: 2; word: root.sure ? "Unsaved work is lost. Sure?" : "Force quit"
                            color: root.sure ? Theme.critical : Theme.card
                            onClicked: { if (!root.sure) { root.sure = true; calm.restart(); return; } Quickshell.execDetached(["python3", "-I", Quickshell.shellPath("scripts/forceclose.py"), "0x" + root.address]); Shell.close(); }
                            Timer { id: calm; interval: 3000; onTriggered: root.sure = false }
                        }
                    }
                }
                Column {
                    width: root.half; spacing: 8
                    Flow {
                        width: parent.width; spacing: 8
                        Tile { icon: "picture_in_picture_alt"; word: "Floating"; lit: root.on.floating; onClicked: root.flip("float", lit) }
                        Tile { icon: "open_in_full"; word: "Maximized"; lit: root.on.max; onClicked: root.act("fullscreen", `mode = "maximized", action = "${lit ? "unset" : "set"}"`) }
                        Tile { icon: "fullscreen"; word: "Full screen"; lit: root.on.full; onClicked: root.act("fullscreen", `mode = "fullscreen", action = "${lit ? "unset" : "set"}"`) }
                        Tile { icon: "push_pin"; word: "On every space"; lit: root.on.pinned; enabled: root.on.floating || lit; onClicked: root.flip("pin", lit) }
                        Tile { icon: "tab_group"; word: "Tab group"; lit: root.on.group; onClicked: { Hyprland.dispatch(`hl.dsp.group.toggle({ ${root.sel} })`); soon.restart(); } }
                        Tile { icon: "center_focus_strong"; word: "Center"; enabled: root.on.floating; onClicked: root.act("center") }
                        Tile { icon: "stop_screen_share"; word: "Hide in shares"; lit: root.yes("no_screen_share"); onClicked: root.prop("no_screen_share", lit ? 0 : 1) }
                        Tile { icon: "coffee"; word: "Keep awake"; lit: /^(1|always)$/.test(root.props.idle_inhibit ?? ""); onClicked: root.prop("idle_inhibit", lit ? 0 : 1) }
                        Tile { icon: "save"; word: root.kept ? "Remembered" : "Remember"; lit: !!root.kept; enabled: root.app !== ""; onClicked: root.keep() }
                    }
                    Label { width: parent.width; wrapMode: Text.Wrap; color: root.wrong ? Theme.critical : Theme.dim; font.pixelSize: Theme.px(11); text: root.wrong || (root.kept ? `${root.app} opens the way it stood when you pressed Remember.` : "Remember opens this app the same way every time.") }
                    Section { text: "Put it on" }
                    Row {
                        width: parent.width; spacing: 3
                        Part { at: 0; of: 5; icon: "align_horizontal_left"; onClicked: root.place(0, 0, 0.5, 1) }
                        Part { at: 1; of: 5; icon: "align_horizontal_right"; onClicked: root.place(0.5, 0, 0.5, 1) }
                        Part { at: 2; of: 5; icon: "align_vertical_top"; onClicked: root.place(0, 0, 1, 0.5) }
                        Part { at: 3; of: 5; icon: "align_vertical_bottom"; onClicked: root.place(0, 0.5, 1, 0.5) }
                        Part { at: 4; of: 5; word: "2/3"; onClicked: root.place(1 / 6, 0.08, 2 / 3, 0.84) }
                    }
                    Row {
                        width: parent.width; spacing: 3
                        Part { at: 0; of: 5; icon: "north_west"; onClicked: root.place(0, 0, 0.5, 0.5) }
                        Part { at: 1; of: 5; icon: "north_east"; onClicked: root.place(0.5, 0, 0.5, 0.5) }
                        Part { at: 2; of: 5; icon: "south_west"; onClicked: root.place(0, 0.5, 0.5, 0.5) }
                        Part { at: 3; of: 5; icon: "south_east"; onClicked: root.place(0.5, 0.5, 0.5, 0.5) }
                        Part { at: 4; of: 5; icon: "picture_in_picture_alt"; onClicked: root.place(0.72, 0.7, 0.28, 0.3) }
                    }
                    Section { text: "Workspace" }
                    Row {
                        id: spaces
                        width: parent.width; spacing: 3
                        readonly property int n: Math.max(5, Math.min(9, Config.s.workspaces))
                        Repeater { model: spaces.n; Part { required property int index; at: index; of: spaces.n + 1; word: index + 1; lit: root.o.workspace?.id === index + 1; onClicked: root.act("move", `workspace = ${index + 1}, follow = false`) } }
                        Part { at: spaces.n; of: spaces.n + 1; icon: "visibility_off"; lit: (root.o.workspace?.id ?? 0) < 0; onClicked: root.act("move", 'workspace = "special:magic", follow = false') }
                    }
                    Section { visible: screens.count > 1; text: "Screen" }
                    Row {
                        visible: screens.count > 1
                        width: parent.width; spacing: 3
                        Repeater { id: screens; model: Hyprland.monitors; Part { required property var modelData; required property int index; at: index; of: screens.count; word: modelData.name; lit: root.mon === modelData; onClicked: root.act("move", `monitor = "${modelData.name}", follow = false`) } }
                    }
                }
            }
        }
    }
}
