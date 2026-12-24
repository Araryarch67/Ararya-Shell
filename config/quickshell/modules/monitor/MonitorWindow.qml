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
    onQuit: Shell.monitoring = false
    property var apps: []
    property var card: null
    property var past: ({ cpu: [], mem: [], gpu: [] })
    property real cpu: 0
    property real mem: 0
    property real gpu: 0
    property real total: 1
    readonly property var keys: ["cpu", "mem", "gpu"]
    readonly property string key: keys[page]
    pages: [{ name: "Processor", icon: "memory", body: list }, { name: "Memory", icon: "memory_alt", body: list }, { name: "Graphics", icon: "view_in_ar", body: list }]
    readonly property var hot: apps.slice().sort((a, b) => b[key] - a[key])[0] ?? null
    readonly property real load: page === 0 ? cpu : page === 1 ? mem : gpu
    mood: load > 0.85 ? "worry" : load > 0.4 ? "work" : "idle"
    says: !hot ? "Reading the meters" : load > 0.85 ? `The fuses are glowing. Most of it is ${hot.name}.` : load > 0.4 ? `Busy behind the machines. ${hot.name} pulls the most.` : "The power room is calm tonight."
    function human(b) { return b >= 1073741824 ? (b / 1073741824).toFixed(1) + " GB" : Math.round(b / 1048576) + " MB"; }
    function stop(a, hard) {
        Quickshell.execDetached(["kill", hard ? "-KILL" : "-TERM", ...a.pids.map(String)]);
    }
    Process {
        running: true
        command: ["setpriv", "--pdeathsig", "TERM", "python3", "-I", Quickshell.shellPath("scripts/procs.py")]
        stdout: SplitParser {
            onRead: line => {
                let d;
                try { d = JSON.parse(line); } catch (e) { return; }
                win.card = d.card;
                win.cpu = Math.min(1, d.apps.reduce((n, a) => n + a.cpu, 0));
                win.gpu = d.card ? Math.max(d.card.use, Math.min(1, d.apps.reduce((n, a) => n + a.gpu, 0))) : Math.min(1, d.apps.reduce((n, a) => n + a.gpu, 0));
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
            win.past = { cpu: add(win.past.cpu, win.cpu), mem: add(win.past.mem, win.mem), gpu: add(win.past.gpu, win.gpu) };
        }
    }
    Component {
        id: list
        Item {
            id: pane
            property string open: ""
            property string find: ""
            Rectangle {
                id: graph
                width: parent.width; height: 168; radius: 26; color: Theme.card; clip: true
                // two minutes, newest on the right
                Canvas {
                    id: paint
                    anchors.fill: parent
                    readonly property var line: win.past[win.key]
                    readonly property color tone: win.load > 0.85 ? Theme.critical : Theme.accent
                    onLineChanged: requestPaint()
                    onToneChanged: requestPaint()
                    onPaint: {
                        const c = getContext("2d"), n = line.length, w = width / 59, y = v => height - 6 - v * (height - 70);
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
                Label { x: 24; y: 14; text: Math.round(win.load * 100) + "%"; bold: true; font.pixelSize: Theme.px(34) }
                Label {
                    anchors { right: parent.right; rightMargin: 24; top: parent.top; topMargin: 24 }
                    color: Theme.dim
                    text: win.page === 0 ? Sys.cpuName : win.page === 1 ? `${win.human(win.mem * win.total)} of ${win.human(win.total)}` : win.card ? `${win.card.name}, ${win.card.mem.toFixed(1)} of ${win.card.of.toFixed(1)} GB, ${win.card.temp}\u00b0C` : "NVIDIA is asleep, or not there"
                }
            }
            Field { id: search; y: 182; width: parent.width; implicitHeight: 40; radius: 20; hint: "Search apps"; onTextChanged: pane.find = text.trim().toLowerCase() }
            ListView {
                id: rows
                anchors { top: search.bottom; topMargin: 10; bottom: parent.bottom; left: parent.left; right: parent.right }
                clip: true; spacing: 4; boundsBehavior: Flickable.StopAtBounds
                readonly property bool still: hover.hovered       // rows must not jump away from the mouse
                property var order: []
                readonly property var sorted: {
                    const k = win.key, l = win.apps.filter(a => pane.find === "" ? a[k] > (k === "mem" ? 2e7 : 0.0005) || a.name === pane.open : a.name.toLowerCase().includes(pane.find));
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
                    readonly property real part: win.page === 1 ? modelData.mem / win.total : modelData[win.key]
                    width: rows.width; height: on ? 104 : 50; radius: 18; clip: true
                    color: on ? Theme.card : "transparent"
                    Behavior on height { Anim {} }
                    Rectangle { height: 50; radius: 18; width: Math.max(36, parent.width * Math.min(1, app.part)); color: Qt.alpha(app.part > 0.5 ? Theme.critical : Theme.accent, 0.16); Behavior on width { Anim { type: Anim.Decel; duration: 700 } } }
                    Label { x: 20; width: parent.width - 250; elide: Text.ElideRight; height: 50; verticalAlignment: Text.AlignVCenter; text: app.modelData.name; font.pixelSize: Theme.px(14) }
                    Label { anchors { right: value.left; rightMargin: 20 } height: 50; verticalAlignment: Text.AlignVCenter; text: app.modelData.pids.length > 1 ? app.modelData.pids.length + " processes" : ""; color: Theme.dim; font.pixelSize: Theme.px(12) }
                    Label { id: value; anchors { right: parent.right; rightMargin: 20 } width: 70; horizontalAlignment: Text.AlignRight; height: 50; verticalAlignment: Text.AlignVCenter; bold: true; text: win.page === 1 ? win.human(app.modelData.mem) : (app.part * 100).toFixed(app.part < 0.1 ? 1 : 0) + "%" }
                    StateLayer { anchors.fill: undefined; width: parent.width; height: 50; onClicked: pane.open = app.on ? "" : app.modelData.name }
                    Row {
                        x: 20; y: 58; spacing: 8
                        Btn { visible: app.modelData.mine; icon: "close"; word: "Ask it to close"; onClicked: win.stop(app.modelData, false) }
                        Btn { visible: app.modelData.mine; danger: true; icon: "dangerous"; word: "Force it to stop"; onClicked: win.stop(app.modelData, true) }
                        Label { visible: !app.modelData.mine; height: 34; verticalAlignment: Text.AlignVCenter; text: "Part of the system, so it can not be stopped here"; color: Theme.dim }
                        Label { visible: app.modelData.mine; height: 34; verticalAlignment: Text.AlignVCenter; leftPadding: 6; text: "Unsaved work is lost when it is forced"; color: Theme.dim; font.pixelSize: Theme.px(12) }
                    }
                }
            }
        }
    }
}
