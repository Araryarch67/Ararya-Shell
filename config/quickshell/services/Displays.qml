pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.config
import "arrange.js" as Arrange

// Connected monitors, display modes, and hotplug. The rules themselves run inside Hyprland (hypr/displays.lua).
Singleton {
    id: root
    property var list: []
    property bool loaded: false
    readonly property var panel: list.find(m => inside(m.name)) ?? null
    readonly property var others: list.filter(m => !inside(m.name)).sort((a, b) => a.name.localeCompare(b.name))
    readonly property bool second: others.length > 0
    // remembered for this set of monitors; a new set starts like its first monitor did (the same in hypr/displays.lua)
    readonly property string mode: second ? (Config.s.displayModes[set] ?? Config.s.displayModes[key(others[0])] ?? "extend") : "internal"
    readonly property var modes: [
        { id: "internal", name: laptop ? "Laptop only" : "First screen only" },
        { id: "mirror", name: "Duplicate" },
        { id: "extend", name: "Extend" },
        { id: "external", name: others.length > 1 ? "Other screens only" : "Second screen only" }
    ]
    function modeName(id) { return modes.find(m => m.id === id)?.name ?? ""; }
    // a desktop computer has no screen of its own: the first monitor takes that place (the same in hypr/displays.lua)
    function builtin(name) { return /^(eDP|LVDS|DSI)/.test(name); }
    readonly property bool laptop: list.some(m => builtin(m.name))
    readonly property string first: laptop ? "" : list.map(m => m.name).sort((a, b) => a < b ? -1 : 1)[0] ?? ""
    function inside(name) { return builtin(name) || name === first; }
    // two of the same kind without a serial number: only their plug tells them apart
    function key(m) { return inside(m.name) || !m.description || list.filter(o => o.description === m.description).length > 1 ? m.name : m.description; }
    readonly property string set: others.map(key).sort().join("|")
    readonly property var live: list.filter(m => !m.disabled && (m.mirrorOf ?? "none") === "none" && m.width > 0)
    readonly property bool pending: before !== null
    // for the small drawings: every screen in the order of its number, and how wide it is for its height
    readonly property var drawn: {
        const all = [...(panel ? [panel] : []), ...others].map(m => { const w = m.width || 16, h = m.height || 9; return { num: String(number(m)), own: inside(m.name), laptop: builtin(m.name), off: others.length > 1 && !!saved(m).off, ratio: Math.max(0.45, Math.min(2.6, m.transform % 2 === 1 ? h / w : w / h)) }; });
        return all.length > 1 ? all : [...all, { num: "2", own: false, laptop: false, off: false, ratio: 16 / 9 }];
    }
    property bool naming: false                 // big numbers on every screen
    function name() { naming = true; unname.restart(); }
    Timer { id: unname; interval: 3500; onTriggered: root.naming = false }
    function number(m) { return (inside(m.name) ? 0 : others.findIndex(o => o.name === m.name) + (panel ? 1 : 0)) + 1; }
    function logical(m) { const t = m.transform % 2 === 1; return { id: m.name, x: m.x, y: m.y, w: Math.round((t ? m.height : m.width) / m.scale), h: Math.round((t ? m.width : m.height) / m.scale) }; }
    function scales(m) { return Arrange.scales(m.width, m.height); }
    function bestScale(m) { return Arrange.best(m, inside(m.name)); }
    function settle(rects, last) { return Arrange.settle(rects, last, 140); }
    function place(rects) {
        hold();
        const all = Object.assign({}, Config.s.displayPlaces), mine = {};
        rects.forEach(r => mine[key(list.find(m => m.name === r.id))] = `${r.x}x${r.y}`);
        all[set] = mine;
        Config.s.displayPlaces = all;
        write();
    }
    function label(m) { return builtin(m.name) ? "Laptop screen" : ([m.make, m.model].filter(s => s).join(" ") || m.name); }
    function saved(m) { return Config.s.displaySaved[key(m)] ?? {}; }

    function setMode(id) {
        if (!second) return;
        if (Shell.open === "displays") Shell.close();
        const all = Object.assign({}, Config.s.displayModes);
        all[set] = id;
        Config.s.displayModes = all;
        write();
    }

    // resolution and friends: undone after a while unless confirmed
    property var before: null
    property int left: 0
    function change(m, values) {
        hold();
        const all = Object.assign({}, Config.s.displaySaved);
        const now = Object.assign({ mode: `${m.width}x${m.height}@${m.refreshRate.toFixed(2)}`, scale: m.scale, transform: m.transform }, all[key(m)] ?? {});
        Object.assign(now, values);
        for (const k in now) if (now[k] === undefined) delete now[k];
        all[key(m)] = now;
        Config.s.displaySaved = all;
        // another size: the places of before could overlap or leave a hole
        const resized = "mode" in values || "scale" in values || "transform" in values || "off" in values;
        if (resized && Config.s.displayPlaces[set]) reflow = true;
        write();
    }
    function forget(m) {
        hold();
        const all = Object.assign({}, Config.s.displaySaved);
        delete all[key(m)];
        Config.s.displaySaved = all;
        if (Config.s.displayPlaces[set]) reflow = true;
        write();
    }
    property bool reflow: false
    function hold() { if (before === null) before = { saved: Config.s.displaySaved, places: Config.s.displayPlaces }; left = 15; }
    function tidy() {
        reflow = false;
        const now = live.map(logical), to = settle(now, "");
        if (before !== null && to.length > 1 && (Object.keys(Config.s.displayPlaces[set] ?? {}).length !== to.length || to.some(r => { const o = now.find(n => n.id === r.id); return o.x !== r.x || o.y !== r.y; }))) { const t = left; place(to); left = t; }
    }
    function keep() { before = null; left = 0; }
    function undo() {
        if (before === null) return;
        Config.s.displaySaved = before.saved;
        Config.s.displayPlaces = before.places;
        reflow = false;
        keep();
        write();
    }
    Timer { running: root.left > 0; interval: 1000; repeat: true; onTriggered: if (--root.left === 0) root.undo() }

    function lua(v) {
        if (typeof v === "string") return JSON.stringify(v);
        if (v && typeof v === "object") return "{ " + Object.entries(v).map(([k, x]) => `[${JSON.stringify(k)}] = ${lua(x)}`).join(", ") + " }";
        return String(v);
    }
    function write() {
        const text = "-- Written by Ararya Shell Settings\nreturn " + lua({ modes: Config.s.displayModes, monitors: Config.s.displaySaved, places: Config.s.displayPlaces }) + "\n";
        save.exec(["sh", "-c", 'printf %s "$1" > "$HOME/.config/hypr/displays-data.lua" && hyprctl reload', "sh", text]);
    }
    Process { id: save }

    // hotplug
    signal plugged(var monitor)
    function refresh() { look.restart(); }
    Timer { id: look; interval: 350; onTriggered: ask.running = true }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (["monitoradded", "monitorremoved", "configreloaded"].includes(event.name)) root.refresh();
        }
    }
    Process {
        id: ask
        running: true
        command: ["hyprctl", "monitors", "all", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                let now;
                try { now = JSON.parse(text).filter(m => m.name !== "FALLBACK"); } catch (e) { return; }
                const old = root.list.map(m => m.name);
                root.list = now;
                const fresh = now.filter(m => !root.inside(m.name) && now.length > 1 && !old.includes(m.name));
                if (old.length > now.length && Shell.open === "displays") Shell.close();
                if (root.loaded && fresh.length > 0) root.arrived(fresh);
                root.loaded = true;
                if (root.reflow) root.tidy();
            }
        }
    }
    function arrived(fresh) {
        const known = Config.s.displayModes[set];
        if (known) Quickshell.execDetached(["notify-send", "-a", "Displays", (fresh.length > 1 ? fresh.length + " screens" : label(fresh[0])) + " connected", modeName(known) + ". Press SUPER + P to change."]);
        else Shell.show("displays");
    }
}
