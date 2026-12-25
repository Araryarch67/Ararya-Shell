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
    // moving ones have a still picture, for previews, colors and the transition
    function moves(path) { return /\.(mp4|m4v|webm|mkv|mov|gif)$/i.test(path); }
    property var stills: ({})
    function picture(path) { return !moves(path) ? path : stills[path] ?? (path === state.path ? state.still : ""); }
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
                still.want(...mine.filter(root.moves));
                root.files = mine.concat(all.filter(f => f.startsWith("/usr/share/hypr/wall")));
                if (root.files.length && (!state.path || !all.includes(state.path) && state.path.startsWith(root.folder + "/"))) root.apply(root.files[0]);     // the first night, or the picture is gone
            }
        }
    }

    Process {
        id: still
        property var queue: []
        property string missed: ""
        function want(...paths) {
            const p = paths.filter(f => !root.stills[f] && !queue.includes(f));
            if (p.length) queue = queue.concat(p);
            if (!running && queue.length) go();
        }
        function go() { command = ["bash", Quickshell.shellPath("scripts/stills.sh"), Quickshell.cachePath("stills"), ...queue]; queue = []; running = true; }
        stdout: SplitParser {
            onRead: line => {
                const [file, picture] = line.split("\t");
                root.stills = Object.assign({}, root.stills, { [file]: picture });
                if (file === state.path && state.still !== picture) root.apply(file);
            }
        }
        onExited: {
            if (queue.length) { Qt.callLater(go); return; }
            if (root.moves(state.path) && !state.still && missed !== state.path) { missed = state.path; Quickshell.execDetached(["notify-send", "-a", "Wallpapers", "This wallpaper can not be shown", state.path.split("/").pop()]); }
        }
    }

    Process {
        id: matugen
        command: root.fixed ? ["python3", root.themes, "apply", Config.s.palette] : ["matugen", "image", root.picture(root.current), "--mode", "dark", "--source-color-index", "0", "--type", Config.s.scheme]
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
