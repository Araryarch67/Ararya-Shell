pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Daftar wallpaper, pilihan saat ini, dan pemanggilan matugen
Singleton {
    id: root
    readonly property string folder: Quickshell.env("HOME") + "/Pictures/Wallpapers"
    readonly property string current: state.path
    property var files: []
    property bool again: false

    function url(path) {
        return path ? "file://" + path.split("/").map(encodeURIComponent).join("/") : "";
    }
    // ---- the ones you pinned come first
    function pinned(path) { return Array.from(Config.s.wallPins).includes(path); }
    function pin(path) { const l = Array.from(Config.s.wallPins); Config.s.wallPins = l.includes(path) ? l.filter(p => p !== path) : [...l, path]; }
    function sorted(pins) { return pins.length ? [...pins.filter(p => files.includes(p)), ...files.filter(f => !pins.includes(f))] : files; }
    // whether a moving one moves: all of them, and this one
    function lively(path) { return Config.s.wallMotion && !Array.from(Config.s.wallStill).includes(path); }
    function enliven(path, on) {
        const l = Array.from(Config.s.wallStill).filter(p => p !== path);
        if (on) Config.s.wallMotion = true; else l.push(path);
        Config.s.wallStill = l;
    }
    // moving ones have a still picture, for previews, colors and the transition
    function moves(path) { return /\.(mp4|m4v|webm|mkv|mov|gif)$/i.test(path); }
    property var stills: ({})
    function picture(path) { return !moves(path) ? path : stills[path] ?? (path === state.path ? state.still : ""); }
    // a small copy, which is there at once
    property var smalls: ({})
    function small(path) { return smalls[path] ?? picture(path); }
    property string glance: ""          // the one in the middle of the list, shown before it hangs
    property bool held: false           // the screen is locked
    function refresh() { scan.running = true; }
    // chosen by hand: the colors come along
    function choose(path) {
        if (!path) return;
        if (Config.s.wallColors) Config.s.palette = "wallpaper";
        apply(path);
    }
    function apply(path) {
        if (!path) return;
        state.path = path;
        state.still = moves(path) ? stills[path] ?? "" : "";
        if (moves(path) && !state.still) { still.want(path); return; }      // comes back here
        // a fixed theme keeps its colors
        if (fixed) return;
        recolor();
    }
    readonly property bool fixed: Config.s.palette !== "wallpaper"
    readonly property string themes: Quickshell.shellPath("scripts/palette.py")
    property var palettes: []
    FileView { path: Quickshell.shellPath("config/palettes.json"); blockLoading: true; onLoaded: root.palettes = JSON.parse(text()) }
    function theme(id) { Config.s.palette = id; recolor(); }
    // only the shell, at once, while you go through the themes; the apps follow with theme()
    function taste(id) { taster.next = id; if (!taster.running) taster.go(); }
    Process {
        id: taster
        property string next: ""
        function go() { command = ["python3", "-I", root.themes, "taste", next, root.small(root.current), Config.s.scheme]; next = ""; running = true; }
        onExited: if (next) Qt.callLater(go)
    }

    function recolor() {
        if (matugen.running) again = true;
        else matugen.running = true;
    }

    FileView {
        path: Quickshell.statePath("wallpaper.json")
        printErrors: false
        blockLoading: true
        onAdapterUpdated: writeAdapter()
        JsonAdapter {
            id: state
            property string path: ""
            property string still: ""
        }
    }

    // Firefox: new profiles get the look at the next start of the shell
    readonly property string fox: (Config.s.firefox ? "on " : "off") + (Config.s.firefox ? Config.s.font + Config.s.firefoxClean : "")
    property bool foxKnown: false
    onFoxChanged: { if (foxKnown) foxSoon.restart(); }
    Component.onCompleted: { foxKnown = true; if (Config.s.firefox) foxSoon.restart(); }
    Timer { id: foxSoon; interval: 1500; onTriggered: Quickshell.execDetached(["python3", "-I", Quickshell.shellPath("scripts/firefox.py"), ...(Config.s.firefox ? ["on", Config.s.font, Config.s.firefoxClean ? "clean" : "all"] : ["off"])]) }

    // Windows programs: at the start, and after every change of the colors or the font
    readonly property string wine: Config.s.windowsLook ? [Theme.base, Theme.card, Theme.text, Theme.accent, Config.s.font].join(" ") : "off"
    onWineChanged: wineSoon.restart()
    Timer { id: wineSoon; interval: 4000; running: true; onTriggered: Quickshell.execDetached(["python3", "-I", Quickshell.shellPath("scripts/winlook.py"), ...(Config.s.windowsLook ? ["on", Config.s.font] : ["off"])]) }

    Process {
        id: scan
        running: true
        command: ["find", "-L", root.folder, "/usr/share/hypr", "-maxdepth", "3", "-type", "f",
            "(", "-iname", "*.jpg", "-o", "-iname", "*.jpeg", "-o", "-iname", "*.png", "-o", "-iname", "*.webp",
            "-o", "-iname", "*.mp4", "-o", "-iname", "*.m4v", "-o", "-iname", "*.webm", "-o", "-iname", "*.mkv", "-o", "-iname", "*.mov", "-o", "-iname", "*.gif", ")"]
        stdout: StdioCollector {
            onStreamFinished: {
                const all = text.split("\n").filter(f => f !== "").sort((a, b) => a.localeCompare(b));
                const mine = all.filter(f => f.startsWith(root.folder + "/"));
                root.files = mine.concat(all.filter(f => f.startsWith("/usr/share/hypr/wall")));
                still.want(...root.files);
                if (root.files.length && (!state.path || !all.includes(state.path) && state.path.startsWith(root.folder + "/"))) root.apply(root.files[0]);     // the first night, or the picture is gone
            }
        }
    }

    Process {
        id: still
        property var queue: []
        property string missed: ""
        property var fresh: ({})
        function want(...paths) {
            const p = paths.filter(f => !root.smalls[f] && !queue.includes(f));
            if (p.length) queue = queue.concat(p);
            if (!running && queue.length) go();
        }
        function go() { command = ["bash", Quickshell.shellPath("scripts/stills.sh"), Quickshell.cachePath("stills"), ...queue]; queue = []; running = true; }
        stdout: SplitParser {
            onRead: line => {
                const [file, picture, small] = line.split("\t");
                if (root.moves(file)) root.stills = Object.assign({}, root.stills, { [file]: picture });
                still.fresh[file] = small; soon.start();
                if (file === state.path && root.moves(file) && state.still !== picture) root.apply(file);
            }
        }
        onExited: {
            if (queue.length) { Qt.callLater(go); return; }
            if (root.moves(state.path) && !state.still && missed !== state.path) { missed = state.path; Quickshell.execDetached(["notify-send", "-a", "Wallpapers", "This wallpaper can not be shown", state.path.split("/").pop()]); }
        }
    }

    Timer { id: soon; interval: 60; onTriggered: { root.smalls = Object.assign({}, root.smalls, still.fresh); still.fresh = {}; } }      // many at once

    Process {
        id: matugen
        command: root.fixed ? ["python3", root.themes, "apply", Config.s.palette] : ["matugen", "image", root.small(root.current), "--mode", "dark", "--source-color-index", "0", "--type", Config.s.scheme]
        stderr: StdioCollector { id: err }
        onExited: code => {
            if (code !== 0) {
                console.warn("colors failed:", err.text);
                Quickshell.execDetached(["notify-send", "Changing colors failed", err.text.slice(-300)]);
            }
        }
        onRunningChanged: {
            if (!running && root.again) {
                root.again = false;
                Qt.callLater(() => matugen.running = true);
            }
        }
    }
}
