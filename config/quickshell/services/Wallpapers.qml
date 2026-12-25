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
    function refresh() { scan.running = true; }
    function apply(path) {
        if (!path) return;
        state.path = path;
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
            "(", "-iname", "*.jpg", "-o", "-iname", "*.jpeg", "-o", "-iname", "*.png", "-o", "-iname", "*.webp", ")"]
        stdout: StdioCollector {
            onStreamFinished: {
                const all = text.split("\n").filter(f => f !== "").sort((a, b) => a.localeCompare(b));
                const mine = all.filter(f => f.startsWith(root.folder + "/"));
                root.files = mine.concat(all.filter(f => f.startsWith("/usr/share/hypr/wall")));
                if (root.files.length && (!state.path || !all.includes(state.path) && state.path.startsWith(root.folder + "/"))) root.apply(root.files[0]);     // the first night, or the picture is gone
            }
        }
    }

    Process {
        id: matugen
        command: root.fixed ? ["python3", root.themes, "apply", Config.s.palette] : ["matugen", "image", root.current, "--mode", "dark", "--source-color-index", "0", "--type", Config.s.scheme]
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
