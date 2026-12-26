import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.components
import qs.services
import qs.modules.apps
import qs.modules.settings

// Ararya Monitor: what keeps the computer busy, and a way to stop it
AppWindow {
    id: win
    title: "Ararya Monitor"
    wide: 1080; tall: 800
    onQuit: Shell.monitoring = false
    property var apps: []
    property var card: null
    property var past: ({ cpu: [], mem: [], gpu: [], disk: [], net: [] })
    property var hard: null                 // clocks, sensors, disks, network
    readonly property real flow: hard ? hard.disks.reduce((n, d) => n + d.read + d.write, 0) : 0
    readonly property real traffic: hard ? hard.net.reduce((n, d) => n + d.down + d.up, 0) : 0
    readonly property real peak: Math.max(1048576, ...(key === "disk" ? past.disk : past.net))      // the graph grows with what it shows
    function rate(b) { return b >= 1e6 ? (b / 1e6).toFixed(1) + " MB/s" : b >= 1000 ? Math.round(b / 1000) + " kB/s" : "0"; }
    function since(s) { const d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60); return d ? `${d} d ${h} h` : h ? `${h} h ${m} min` : m ? `${m} min` : `${Math.floor(s)} s`; }
    property real cpu: 0
    property real mem: 0
    property real gpu: 0                    // of the busier card, which is the one the page names
    readonly property bool built: !!hard?.igpu && (!card || (hard.igpu.use ?? 0) >= card.use)
    readonly property string nv: card ? `${card.mem.toFixed(1)} of ${card.of.toFixed(1)} GB, ${card.temp}\u00b0C` : ""
    readonly property string soft: !hard?.igpu ? "" : hard.igpu.of ? `${human(hard.igpu.mem)} of ${human(hard.igpu.of)}` : hard.igpu.mhz ? `${hard.igpu.mhz} of ${hard.igpu.top} MHz` : "resting"
    property real total: 1
    readonly property var keys: ["cpu", "mem", "gpu", "disk", "net", "all"]
    readonly property string key: keys[page]
    pages: [{ name: "Processor", icon: "memory", body: list }, { name: "Memory", icon: "memory_alt", body: list }, { name: "Graphics", icon: "view_in_ar", body: list }, { name: "Disks", icon: "hard_drive", body: list }, { name: "Network", icon: "lan", body: wires }, { name: "Sensors", icon: "device_thermostat", body: sensors }]
    readonly property var hot: apps.slice().sort((a, b) => b[key] - a[key])[0] ?? null
    readonly property real load: page === 0 ? cpu : page === 1 ? mem : page === 2 ? gpu : page === 3 ? Math.max(0, ...(hard?.disks.map(d => d.busy) ?? [])) : 0
    mood: load > 0.85 ? "worry" : load > 0.4 ? "work" : "idle"
    says: !hot ? "Reading the meters" : page === 4 ? (traffic > 1e6 ? "The wires are humming." : "Hardly a word on the wire.") : page === 5 ? `${Math.round(Math.max(0, ...(hard?.temps.map(t => t.c) ?? [0])))}\u00b0C at the hottest spot.` : load > 0.85 ? `The fuses are glowing. Most of it is ${hot.name}.` : load > 0.4 ? `Busy behind the machines. ${hot.name} pulls the most.` : "The power room is calm tonight."
    function human(b) { return b >= 1073741824 ? (b / 1073741824).toFixed(1) + " GB" : Math.round(b / 1048576) + " MB"; }
    function stop(a, hard) {
        Quickshell.execDetached(["kill", hard ? "-KILL" : "-TERM", ...a.pids.map(String)]);
        asked = Object.assign({}, asked, { [a.name]: Date.now() });
    }
    property var asked: ({})               // when an app was told to close
    property string sure: ""               // the app that is about to be forced
    Timer { running: win.sure !== ""; interval: 4000; onTriggered: win.sure = "" }
    // what the desktop itself lives on
    readonly property var core: ({ Hyprland: "This is your desktop: stopping it would close everything", quickshell: "This is Ararya Shell itself: the bar, the panels and this window", qs: "This is Ararya Shell itself: the bar, the panels and this window",
        "dbus-broker": "Apps talk to each other through it: stopping it ends your session", "dbus-daemon": "Apps talk to each other through it: stopping it ends your session", systemd: "It keeps your session together: stopping it logs you out", Xwayland: "Older apps and most games are drawn by it: stopping it closes them all" })
    property var known: ({})               // what an app is, from its package
    function tell(a) { if (known[a.name] || about.running) return; about.app = a.name; about.command = ["python3", "-I", Quickshell.shellPath("scripts/procs.py"), "about", String(a.procs[0]?.pid ?? a.pids[0])]; about.running = true; }
    Process { id: about; property string app; stdout: StdioCollector { onStreamFinished: { try { win.known = Object.assign({}, win.known, { [about.app]: JSON.parse(text) }); } catch (e) {} } } }
    Process {
        running: true
        command: ["setpriv", "--pdeathsig", "TERM", "python3", "-I", Quickshell.shellPath("scripts/procs.py")]
        stdout: SplitParser {
            onRead: line => {
                let d;
                try { d = JSON.parse(line); } catch (e) { return; }
                win.card = d.card; win.hard = d.hard;
                for (const a of d.apps) a.disk = a.read + a.write;
                win.cpu = Math.min(1, d.apps.reduce((n, a) => n + a.cpu, 0));
                win.gpu = Math.max(d.card?.use ?? 0, d.hard.igpu?.use ?? 0);
                win.apps = d.apps;
                memory.reload();
            }
        }
    }
    FileView {
        id: memory
        path: "/proc/meminfo"
        onLoaded: {
            const v = k => Number(new RegExp(k + ":\\s+(\\d+)").exec(text())?.[1] ?? 0) * 1024;
            win.total = v("MemTotal"); win.mem = 1 - v("MemAvailable") / win.total;
            const add = (l, n) => [...l, n].slice(-60);
            win.past = { cpu: add(win.past.cpu, win.cpu), mem: add(win.past.mem, win.mem), gpu: add(win.past.gpu, win.gpu), disk: add(win.past.disk, win.flow), net: add(win.past.net, win.traffic) };
        }
    }
    component Graph: Rectangle {
        id: graph
        property string big: Math.round(win.load * 100) + "%"
        property string words
        property var line: win.past[win.key] ?? []
        property real full: 1
        width: parent?.width ?? 0; height: 118; radius: 26; color: Theme.card; clip: true
        // two minutes, newest on the right
        Canvas {
            id: paint
            anchors.fill: parent
            readonly property var line: graph.line
            readonly property color tone: win.load > 0.85 ? Theme.critical : Theme.accent
            onLineChanged: requestPaint()
            onToneChanged: requestPaint()
            onPaint: {
                const c = getContext("2d"), n = line.length, w = width / 59, y = v => height - 6 - Math.min(1, v / graph.full) * (height - 62);
                c.reset();
                if (n < 2) return;
                const x = i => width - (n - 1 - i) * w;
                c.beginPath(); c.moveTo(x(0), y(line[0]));
                for (let i = 1; i < n; i++) { const m = (x(i - 1) + x(i)) / 2; c.bezierCurveTo(m, y(line[i - 1]), m, y(line[i]), x(i), y(line[i])); }
                c.strokeStyle = tone; c.lineWidth = 2.5; c.stroke();
                c.lineTo(width, height); c.lineTo(x(0), height); c.closePath();
                const g = c.createLinearGradient(0, 40, 0, height); g.addColorStop(0, Qt.alpha(tone, 0.34)); g.addColorStop(1, Qt.alpha(tone, 0.02));
                c.fillStyle = g; c.fill();
            }
        }
        Label { id: much; x: 24; y: 10; text: graph.big; bold: true; font.pixelSize: Theme.px(30) }
        Label { anchors { left: much.right; leftMargin: 24; right: parent.right; rightMargin: 24; top: parent.top; topMargin: 20 } horizontalAlignment: Text.AlignRight; elide: Text.ElideRight; color: Theme.dim; text: graph.words }
    }
    // small facts in a row
    component Facts: Flow {
        id: facts
        property var all: []
        width: parent?.width ?? 0; spacing: 6
        Repeater {
            model: facts.all.length
            Rectangle {
                id: fact
                required property int index
                readonly property var f: facts.all[index] ?? ["", ""]
                width: pair.implicitWidth + 26; height: 32; radius: 16; color: Theme.card
                Row { id: pair; anchors.centerIn: parent; spacing: 7
                    Label { text: fact.f[0]; color: Theme.dim; font.pixelSize: Theme.px(12) }
                    Label { text: fact.f[1]; bold: true; font.pixelSize: Theme.px(12); color: fact.f[2] ? Theme.critical : Theme.text } }
            }
        }
    }
    // every thread of the processor
    component Cores: Grid {
        id: cores
        readonly property var all: win.hard?.cores ?? []
        width: parent?.width ?? 0; spacing: 5
        columns: all.length > 32 ? 16 : all.length > 16 ? 12 : Math.max(4, Math.min(8, all.length))
        Repeater {
            model: cores.all.length
            Rectangle {
                id: cell
                required property int index
                readonly property var c: cores.all[index] ?? { i: 0, use: 0, mhz: 0, kind: "", temp: 0 }
                width: (cores.width - (cores.columns - 1) * 5) / cores.columns; height: 46; radius: 12; color: Theme.card; clip: true
                Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: parent.height * cell.c.use; color: Qt.alpha(cell.c.use > 0.85 ? Theme.critical : Theme.accent, 0.34); Behavior on height { Anim { type: Anim.Decel; duration: 700 } } }
                Label { x: 9; y: 6; text: cell.c.i; bold: true; font.pixelSize: Theme.px(12) }
                Label { anchors { right: parent.right; rightMargin: 9 } y: 6; text: Math.round(cell.c.use * 100) + "%"; font.pixelSize: Theme.px(12); color: Theme.variant }
                Label { x: 9; y: 25; text: (cell.c.mhz / 1000).toFixed(1) + " GHz"; font.pixelSize: Theme.px(10); color: Theme.dim }
                Label { anchors { right: parent.right; rightMargin: 9 } y: 25; visible: cell.width > 74; text: cell.c.kind; font.pixelSize: Theme.px(10); color: Theme.dim }
            }
        }
    }
    // where the memory went
    component Split: Column {
        id: split
        readonly property var m: win.hard?.mem ?? null
        readonly property var parts: m ? [{ n: "Programs", v: m.total - m.free - m.cache - m.shared - m.kernel, a: 1 }, { n: "Shared", v: m.shared, a: 0.7 }, { n: "Kernel", v: m.kernel, a: 0.5 }, { n: "Cache, given back when needed", v: m.cache, a: 0.28 }, { n: "Unused", v: m.free, a: 0.08 }] : []
        width: parent?.width ?? 0; spacing: 8
        Row { width: parent.width; height: 22; spacing: 3; Repeater { model: split.parts.length; Rectangle { required property int index; readonly property var p: split.parts[index] ?? { v: 0, a: 0 }; height: 22; radius: 7; width: Math.max(4, (split.width - 12) * p.v / (split.m?.total ?? 1)); color: Qt.alpha(Theme.accent, p.a) } } }
        Facts { all: [["Still available", win.human(win.total * (1 - win.mem))]].concat(split.parts.map(p => [p.n, win.human(p.v)])).concat(split.m ? [["Swap", split.m.swapOf ? `${win.human(split.m.swap)} of ${win.human(split.m.swapOf)}` : "none"], ...(split.m.zram ? [["Compressed to", win.human(split.m.zram)]] : []), ["Waiting to be written", win.human(split.m.dirty)]] : []) }
    }
    Component {
        id: wires
        Flickable {
            clip: true; contentHeight: netCol.implicitHeight; boundsBehavior: Flickable.StopAtBounds
            Column {
                id: netCol
                width: parent.width; spacing: 12
                Graph { height: 168; big: win.rate(win.traffic); full: win.peak; words: "Down and up together, highest " + win.rate(win.peak) }
                Repeater {
                    model: (win.hard?.net ?? []).length
                    Rectangle {
                        id: port
                        required property int index
                        readonly property var n: win.hard?.net[index] ?? { name: "", down: 0, up: 0, got: 0, sent: 0 }
                        width: netCol.width; height: 92; radius: 24; color: Theme.card; opacity: n.on ? 1 : 0.6
                        Icon { x: 22; anchors.verticalCenter: parent.verticalCenter; text: port.n.wifi ? "wifi" : "lan"; size: 26; color: port.n.on ? Theme.accent : Theme.dim }
                        Column { x: 68; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                            Label { text: port.n.wifi ? "Wi-Fi" : "Cable"; bold: true; font.pixelSize: Theme.px(16) }
                            Label { text: port.n.name + (port.n.on ? port.n.speed ? `, linked at ${port.n.speed} Mbit/s` : "" : ", not connected"); color: Theme.dim; font.pixelSize: Theme.px(12) }
                            Label { text: `${win.human(port.n.got)} received and ${win.human(port.n.sent)} sent since start-up`; color: Theme.dim; font.pixelSize: Theme.px(12) } }
                        Row { anchors { right: parent.right; rightMargin: 22; verticalCenter: parent.verticalCenter } spacing: 22
                            Repeater { model: [["arrow_downward", port.n.down], ["arrow_upward", port.n.up]]; Row { required property var modelData; spacing: 6; Icon { text: modelData[0]; size: 18; color: Theme.accent; anchors.verticalCenter: parent.verticalCenter } Label { text: win.rate(modelData[1]); bold: true; width: 80 } } } }
                    }
                }
            }
        }
    }
    Component {
        id: sensors
        Flickable {
            id: sense
            clip: true; contentHeight: warm.implicitHeight; boundsBehavior: Flickable.StopAtBounds
            readonly property var h: win.hard
            readonly property var physical: { const seen = {}; for (const c of h?.cores ?? []) if (c.temp && !seen[c.core]) seen[c.core] = { name: (c.kind ? c.kind + " core " : "Core ") + c.i, c: c.temp }; return Object.values(seen); }
            Column {
                id: warm
                width: parent.width; spacing: 14
                Repeater {
                    model: [{ t: "Temperatures", l: (sense.h?.temps ?? []).concat(win.card ? [{ name: win.card.name, c: win.card.temp }] : []) }, { t: "Processor cores", l: sense.physical }]
                    Column {
                        id: set
                        required property var modelData
                        visible: modelData.l.length > 0
                        width: warm.width; spacing: 8
                        Label { x: 6; text: set.modelData.t; bold: true; color: Theme.accent; font.pixelSize: Theme.px(13) }
                        Grid {
                            columns: 4; spacing: 8
                            Repeater {
                                model: set.modelData.l
                                Rectangle {
                                    id: heat
                                    required property var modelData
                                    readonly property bool hot: modelData.c > 88
                                    width: (warm.width - 24) / 4; height: 62; radius: 18; color: Theme.card; clip: true
                                    Rectangle { anchors { left: parent.left; bottom: parent.bottom } height: 5; width: parent.width * Math.min(1, heat.modelData.c / 100); color: heat.hot ? Theme.critical : Theme.accent; radius: 2 }
                                    Label { x: 16; y: 9; width: parent.width - 32; elide: Text.ElideRight; text: heat.modelData.name; color: Theme.dim; font.pixelSize: Theme.px(12) }
                                    Label { x: 16; y: 28; text: Math.round(heat.modelData.c) + "\u00b0C"; bold: true; font.pixelSize: Theme.px(17); color: heat.hot ? Theme.critical : Theme.text }
                                }
                            }
                        }
                    }
                }
                Label { x: 6; text: "This computer"; bold: true; color: Theme.accent; font.pixelSize: Theme.px(13) }
                Facts { all: sense.h ? [...sense.h.fans.map((f, i) => ["Fan " + (i + 1), f + " rpm"]), ["Kernel", sense.h.kernel], ["Running for", win.since(sense.h.up)], ["Threads", String(sense.h.tasks)], ["Energy", sense.h.governor.replace(/_/g, " ")],
                    ["Waiting for the processor", sense.h.wait.cpu + "%", sense.h.wait.cpu > 20], ["for memory", sense.h.wait.memory + "%", sense.h.wait.memory > 10], ["for disks", sense.h.wait.io + "%", sense.h.wait.io > 20]] : [] }
            }
        }
    }
    Component {
        id: list
        Item {
            id: pane
            property string open: ""
            property string find: ""
            Column {
                id: head
                width: parent.width; spacing: 10
                Graph {
                    big: win.page === 3 ? win.rate(win.flow) : Math.round(win.load * 100) + "%"; full: win.page === 3 ? win.peak : 1
                    words: win.page === 0 ? win.hard?.model ?? "" : win.page === 1 ? `${win.human(win.mem * win.total)} of ${win.human(win.total)}` : win.page === 3 ? "Read and written, all disks together" : win.built ? `${win.hard.igpu.name}, ${win.soft}` : win.card ? `${win.card.name}, ${win.nv}` : "No graphics card tells how busy it is"
                }
                Cores { visible: win.page === 0 }
                Facts { visible: win.page === 0; all: win.hard ? [["Load", win.hard.load.map(l => l.toFixed(2)).join("  ")], ["Fastest now", (Math.max(...win.hard.cores.map(c => c.mhz)) / 1000).toFixed(1) + " of " + (win.hard.top / 1000).toFixed(1) + " GHz"], ["Threads", String(win.hard.tasks)], ["Energy", win.hard.governor.replace(/_/g, " ")]] : [] }
                Split { visible: win.page === 1 }
                Facts { visible: win.page === 2; all: !win.hard?.igpu ? [] : win.built ? [["NVIDIA", win.card ? `${Math.round(win.card.use * 100)}%, ${win.nv}` : "asleep, or not there"]] : [[win.hard.igpu.name, `${Math.round((win.hard.igpu.use ?? 0) * 100)}%, ${win.soft}`]] }
                Facts { visible: win.page === 3; all: (win.hard?.disks ?? []).map(d => [d.model || d.name, `${Math.round(d.busy * 100)}% busy, reads ${win.rate(d.read)}, writes ${win.rate(d.write)}`, d.busy > 0.85]) }
            }
            Field { id: search; anchors { top: head.bottom; topMargin: 10 } width: parent.width; implicitHeight: 40; radius: 20; hint: "Search apps"; onTextChanged: pane.find = text.trim().toLowerCase() }
            ListView {
                id: rows
                anchors { top: search.bottom; topMargin: 10; bottom: parent.bottom; left: parent.left; right: parent.right }
                clip: true; spacing: 4; boundsBehavior: Flickable.StopAtBounds
                readonly property bool still: hover.hovered       // rows must not jump away from the mouse
                property var order: []
                readonly property var sorted: {
                    const k = win.key, l = win.apps.filter(a => pane.find === "" ? a[k] > (k === "mem" ? 2e7 : k === "disk" ? 500 : 0.0005) || a.name === pane.open : a.name.toLowerCase().includes(pane.find));
                    const at = n => { const i = order.indexOf(n); return i < 0 ? 999 : i; };
                    return l.sort((a, b) => still && order.length ? at(a.name) - at(b.name) : b[k] - a[k]).slice(0, 40);
                }
                onSortedChanged: if (!still) order = sorted.map(a => a.name)
                HoverHandler { id: hover }
                model: ScriptModel { values: rows.sorted; objectProp: "name" }
                move: Transition { Anim { property: "y" } }
                displaced: Transition { Anim { property: "y" } }
                add: Transition { Anim { property: "opacity"; from: 0; to: 1; type: Anim.Effects } }
                delegate: Rectangle {
                    id: app
                    required property var modelData
                    readonly property bool on: pane.open === modelData.name
                    readonly property bool desk: !!win.core[modelData.name]
                    readonly property var info: win.known[modelData.name] ?? null
                    readonly property bool stays: modelData.mine && !desk && Date.now() - (win.asked[modelData.name] ?? Date.now()) > 5000 && modelData.pids.length > 0
                    readonly property real part: win.page === 1 ? modelData.mem / win.total : win.page === 3 ? modelData.disk / win.peak : modelData[win.key] ?? 0
                    width: rows.width; height: on ? 110 + inner.implicitHeight : 50; radius: 18; clip: true
                    readonly property var first: modelData.procs[0] ?? { core: 0 }
                    color: on ? Theme.card : "transparent"
                    Behavior on height { Anim {} }
                    Rectangle { height: 50; radius: 18; width: Math.max(36, parent.width * Math.min(1, app.part)); color: Qt.alpha(app.part > 0.5 ? Theme.critical : Theme.accent, 0.16); Behavior on width { Anim { type: Anim.Decel; duration: 700 } } }
                    Label { x: 20; width: parent.width - 400; elide: Text.ElideRight; height: 50; verticalAlignment: Text.AlignVCenter; text: app.modelData.name; font.pixelSize: Theme.px(14) }
                    Label { anchors { right: value.left; rightMargin: 20 } height: 50; verticalAlignment: Text.AlignVCenter; text: [win.page === 2 && win.card && win.hard?.igpu ? app.modelData.on : "", win.page === 0 ? "core " + [...new Set(app.modelData.procs.filter(p => p.cpu > 0).slice(0, 3).map(p => p.core))].join(", ").replace(/^$/, String(app.first.core)) : "", app.modelData.pids.length > 1 ? app.modelData.pids.length + " processes" : "", app.modelData.threads + (app.modelData.threads === 1 ? " thread" : " threads")].filter(t => t).join("  \u00b7  "); color: Theme.dim; font.pixelSize: Theme.px(12) }
                    Label { id: value; anchors { right: parent.right; rightMargin: 20 } width: 78; horizontalAlignment: Text.AlignRight; height: 50; verticalAlignment: Text.AlignVCenter; bold: true; text: win.page === 1 ? win.human(app.modelData.mem) : win.page === 3 ? win.rate(app.modelData.disk) : (app.part * 100).toFixed(app.part < 0.1 ? 1 : 0) + "%" }
                    StateLayer { anchors.fill: undefined; width: parent.width; height: 50; onClicked: { pane.open = app.on ? "" : app.modelData.name; if (app.on) win.tell(app.modelData); } }
                    Column {
                        id: inner
                        x: 20; y: 52; width: parent.width - 40; visible: app.on
                        Label { visible: text !== ""; width: parent.width; bottomPadding: 8; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; textFormat: Text.PlainText; text: app.info?.what ?? ""; color: app.info?.odd ? Theme.critical : Theme.text }
                        readonly property var wide: [0.13, 0.1, 0.13, 0.17, 0.13, 0.16, 0.18]
                        Repeater {
                            model: app.on ? [["Process", "Core", "Threads", "State", "Processor", "Memory", "Running for"], ...app.modelData.procs.map(p => [p.pid, p.core, p.threads, ({ R: "running", S: "waiting", D: "waits for disk", T: "paused", Z: "ended", I: "idle" })[p.state] ?? p.state, (p.cpu * 100).toFixed(1) + "%", win.human(p.mem), win.since((win.hard?.up ?? 0) - p.age)])] : []
                            Row { id: line; required property var modelData; required property int index; height: 24
                                Repeater { model: line.modelData; Label { required property var modelData; required property int index; width: inner.width * inner.wide[index]; elide: Text.ElideRight; text: String(modelData); color: line.index ? Theme.variant : Theme.dim; font.pixelSize: Theme.px(12) } } }
                        }
                        Label { height: 26; verticalAlignment: Text.AlignVCenter; color: Theme.dim; font.pixelSize: Theme.px(12)
                            text: [app.modelData.pids.length > 6 ? `and ${app.modelData.pids.length - 6} more` : "", app.modelData.mine ? `reads ${win.rate(app.modelData.read)}, writes ${win.rate(app.modelData.write)}` : ""].filter(t => t).join(", ") }
                    }
                    Row {
                        x: 20; y: 58 + inner.implicitHeight; spacing: 8
                        Label { visible: app.desk; height: 34; verticalAlignment: Text.AlignVCenter; text: win.core[app.modelData.name] ?? ""; color: Theme.dim }
                        Btn { visible: app.modelData.mine && !app.desk; icon: "close"; word: "Ask it to close"; onClicked: win.stop(app.modelData, false) }
                        Btn { visible: app.modelData.mine && !app.desk; danger: win.sure === app.modelData.name; icon: "dangerous"; word: danger ? "Force it? Unsaved work is lost" : "Force it to stop"; onClicked: { if (danger) { win.sure = ""; win.stop(app.modelData, true); } else win.sure = app.modelData.name; } }
                        Label { visible: !app.modelData.mine; height: 34; verticalAlignment: Text.AlignVCenter; text: "Part of the system, so it can not be stopped here"; color: Theme.dim }
                        Label { visible: app.modelData.mine && !app.desk; height: 34; verticalAlignment: Text.AlignVCenter; leftPadding: 6; text: app.stays ? "Still open. It may be asking you something in its window" : win.asked[app.modelData.name] ? "Asked to close..." : ""; color: Theme.dim; font.pixelSize: Theme.px(12) }
                    }
                }
            }
        }
    }
}
