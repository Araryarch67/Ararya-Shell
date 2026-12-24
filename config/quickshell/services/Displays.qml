pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.config

// Connected monitors, display modes, and hotplug. The rules themselves run inside Hyprland (hypr/displays.lua).
Singleton {
    id: root
    property var list: []
    property bool loaded: false
    readonly property var panel: list.find(m => inside(m.name)) ?? null
    readonly property var others: list.filter(m => !inside(m.name)).sort((a, b) => a.name.localeCompare(b.name))
    readonly property bool second: others.length > 0
    readonly property string mode: second ? (Config.s.displayModes[key(others[0])] ?? "extend") : "internal"
    readonly property var modes: [
        { id: "internal", name: "Laptop only" },
        { id: "mirror", name: "Duplicate" },
        { id: "extend", name: "Extend" },
        { id: "external", name: "Second screen only" }
    ]
    function modeName(id) { return modes.find(m => m.id === id)?.name ?? ""; }
    function inside(name) { return /^(eDP|LVDS|DSI)/.test(name); }
    function key(m) { return inside(m.name) ? m.name : (m.description || m.name); }
    function label(m) { return inside(m.name) ? "Laptop screen" : ([m.make, m.model].filter(s => s).join(" ") || m.name); }
    function saved(m) { return Config.s.displaySaved[key(m)] ?? {}; }

    function setMode(id) {
        if (!second) return;
        if (Shell.open === "displays") Shell.close();
        const all = Object.assign({}, Config.s.displayModes);
        others.forEach(m => all[key(m)] = id);
        Config.s.displayModes = all;
        write();
    }

    // resolution and friends: undone after a while unless confirmed
    property var before: null
    property int left: 0
    function change(m, values) {
        if (before === null) before = Config.s.displaySaved;
        const all = Object.assign({}, Config.s.displaySaved);
        const now = Object.assign({ mode: `${m.width}x${m.height}@${m.refreshRate.toFixed(2)}`, scale: m.scale, transform: m.transform }, all[key(m)] ?? {});
        Object.assign(now, values);
        for (const k in now) if (now[k] === undefined) delete now[k];
        all[key(m)] = now;
        Config.s.displaySaved = all;
        left = 12;
        write();
    }
    function keep() { before = null; left = 0; }
    function undo() {
        if (before === null) return;
        Config.s.displaySaved = before;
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
        const text = "-- Written by Ararya Shell Settings\nreturn " + lua({ modes: Config.s.displayModes, monitors: Config.s.displaySaved }) + "\n";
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
                const fresh = now.filter(m => !root.inside(m.name) && !old.includes(m.name));
                if (old.length > now.length && Shell.open === "displays") Shell.close();
                if (root.loaded && fresh.length > 0) root.arrived(fresh[0]);
                root.loaded = true;
            }
        }
    }
    function arrived(m) {
        const known = Config.s.displayModes[key(m)];
        if (known) Quickshell.execDetached(["notify-send", "-a", "Displays", label(m) + " connected", modeName(known) + ". Press SUPER + P to change."]);
        else Shell.show("displays");
    }
}
