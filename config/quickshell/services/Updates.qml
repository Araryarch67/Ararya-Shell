pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Waiting updates from Arch, the AUR, Flatpak, GitHub, Git and firmware, and Arch news (scripts/updates.py). Looks every three hours.
Singleton {
    id: root
    property var data: ({ updates: [], news: [], download: 0, restart: false, last: 0, checked: 0, error: "", version: "", releases: [], shellError: "", trouble: {}, sources: [], free: 0, waiting: [], old: [], helper: "", flatpak: false, firmware: false })
    // what this computer runs, for the names on the pages
    readonly property string distro: (os.text().match(/^NAME="?([^"\n]+)/m)?.[1] ?? "Arch").replace(/ (GNU\/)?Linux.*/, "")
    readonly property bool arch: /^ID(_LIKE)?=.*\barch/m.test(os.text())
    FileView { id: os; path: "/etc/os-release"; blockLoading: true }
    readonly property int count: data.updates.length
    readonly property bool busy: ask.running
    // the shell itself
    readonly property string version: own.text().trim()
    readonly property string next: data.releases.find(r => newer(r.version, version))?.version ?? ""
    function newer(a, b) { const x = a.split(".").map(Number), y = b.split(".").map(Number); for (let i = 0; i < 3; i++) if (x[i] !== y[i]) return x[i] > (y[i] ?? 0); return false; }
    FileView { id: own; path: Quickshell.shellPath("VERSION"); blockLoading: true; watchChanges: true; onFileChanged: reload() }
    function installShell() { if (next) Jobs.run("Ararya Shell " + next, ["bash", Quickshell.shellPath("scripts/shell-update.sh"), next], { tag: "updates" }); }
    // after an update, say so once
    Timer { running: true; interval: 4000; onTriggered: {
        const was = Config.s.version;
        if (!root.version || was === root.version) return;
        Config.s.version = root.version;
        if (was) greet.running = true;
    } }
    Process {
        id: greet
        // the shell opens the page itself (Notifs), so a click also works after a restart
        command: ["notify-send", "-a", "Ararya Shell", "-h", "string:x-ararya-open:new", "Welcome to version " + root.version, "Click to see what is new"]
    }
    readonly property var fresh: data.news.filter(n => n.fresh)
    function size(b) { return b >= 1e9 ? (b / 1e9).toFixed(1) + " GB" : b >= 1e6 ? Math.round(b / 1e6) + " MB" : Math.max(1, Math.round(b / 1e3)) + " KB"; }
    // room for the download, and for what comes out of it
    readonly property bool tight: data.download > 0 && data.free > 0 && data.free < data.download * 4
    readonly property int days: data.last ? Math.floor((Date.now() / 1000 - data.last) / 86400) : 0
    property bool twice: false
    function check() { if (ask.running) twice = true; else ask.running = true; }
    // where they come from; firmware is never part of "all", because it restarts the computer
    readonly property var kinds: [{ id: "arch", name: distro }, { id: "aur", name: "AUR" }, { id: "flatpak", name: "Flatpak" }, { id: "own", name: "GitHub" }, { id: "git", name: "Git" }, { id: "firmware", name: "Firmware" }]
    readonly property var here: kinds.filter(k => data.updates.some(u => u.from === k.id))
    readonly property string script: Quickshell.shellPath("scripts/updates.py")
    // what you build from Git is a job of its own: its command may want more than pacman
    function install(what) {
        const all = what ?? here.map(k => k.id).filter(k => k !== "firmware"), git = all.filter(k => k.startsWith("git")), rest = all.filter(k => !k.startsWith("git"));
        if (rest.length) Jobs.run(rest.length === 1 && rest[0] === "firmware" ? "Firmware" : "Updates", ["python3", "-I", script, "install", ...rest], { tag: "updates", only: ["pacman"] });
        if (git.length) Jobs.run(git.length === 1 && git[0] !== "git" ? "Building " + git[0].slice(4) : "Programs from Git", ["python3", "-I", script, "install", ...git], { tag: "updates" });
    }
    Connections { target: Jobs; function onEnded(j) { if (["updates", "packages", "store"].includes(j.tag)) root.check(); } }

    // updated, but still open in the old version: say so once, and open it again when you want
    property string stuck: ""
    property var told: []
    property string going
    readonly property bool leaving: bye.running
    signal reopened(string id)
    function reopen(id) { if (bye.running) return; stuck = ""; going = id; bye.running = true; }
    onDataChanged: {
        const l = data.old ?? [], first = l.filter(a => !told.includes(a.id));
        told = l.map(a => a.id);
        if (!l.length) stuck = "";
        if (first.length) Quickshell.execDetached(["notify-send", "-a", "Ararya Shell", "-h", "string:x-ararya-open:updates", first.map(a => a.name).join(" and ") + (first.length === 1 ? " has" : " have") + " a new version", "The old one is still open. Click to open it again"]);
    }
    Process {
        id: bye
        command: ["python3", "-I", Quickshell.shellPath("scripts/store.py"), "leave", root.going]
        stdout: StdioCollector { id: last }
        onExited: {
            let d = { error: "It could not be closed. Quit it yourself, and open it again" }; try { d = JSON.parse(last.text); } catch (e) {}
            if (d.error) { root.stuck = d.error; return; }
            if (!DefaultApps.start(root.going)) root.stuck = "It is closed. Open it from the launcher";
            root.data = Object.assign({}, root.data, { old: (root.data.old ?? []).filter(a => a.id !== root.going) }); root.reopened(root.going);
        }
    }

    // programs you build from Git
    property string wrong: ""
    property string added: ""
    readonly property bool working: hand.running
    function source(args) { if (hand.running) return; wrong = ""; added = ""; hand.command = ["python3", "-I", script, ...args]; hand.running = true; }
    Process {
        id: hand
        stdout: StdioCollector { id: palm }
        onExited: { let d = { error: "Stopped unexpectedly" }; try { d = JSON.parse(palm.text); } catch (e) {} if (d.error) root.wrong = d.error; else root.added = d.name ?? ""; root.check(); }
    }
    Timer { running: Config.s.updCheck; interval: 45000; onTriggered: { root.check(); every.start(); } }
    Timer { id: every; interval: 3 * 3600 * 1000; repeat: true; onTriggered: if (Config.s.updCheck) root.check() }
    FileView { path: "/var/log/pacman.log"; watchChanges: true; preload: false; onFileChanged: if (root.data.checked) after.restart() }
    Timer { id: after; interval: 6000; onTriggered: root.check() }
    Process {
        id: ask
        command: ["python3", "-I", Quickshell.shellPath("scripts/updates.py")]
        onExited: if (root.twice) { root.twice = false; Qt.callLater(root.check); }
        stdout: StdioCollector { onStreamFinished: { try { const d = JSON.parse(text); if (d.error) d.updates = [...root.data.updates.filter(u => u.from === "arch"), ...d.updates]; if (d.shellError && !d.releases.length) d.releases = root.data.releases; root.data = d; } catch (e) {} } }
    }
}
