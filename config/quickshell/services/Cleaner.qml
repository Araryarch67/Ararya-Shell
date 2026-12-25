pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// What can be cleaned from the disk (scripts/sweep.py). It goes on when the window is closed
Singleton {
    id: root
    property var items: []
    property real free: 0
    property real total: 0
    property bool known: false             // it has looked
    property var picked: ({})
    property string now: ""                // what it is at
    property real freed: 0
    property string error: ""
    readonly property bool running: work.running || Jobs.has("clean")
    readonly property bool looking: look.running
    readonly property string script: Quickshell.shellPath("scripts/sweep.py")
    readonly property var safe: items.filter(i => i.safe && !i.used)
    readonly property var chosen: items.filter(i => picked[i.id] && !i.used)

    function human(b) { return b >= 1e9 ? (b / 1e9).toFixed(1) + " GB" : Math.max(1, Math.round(b / 1e6)) + " MB"; }
    function sum(list) { return list.reduce((n, i) => n + i.size, 0); }
    function refresh() { if (!running) look.running = true; }
    function pick(i) { const p = Object.assign({}, picked); p[i.id] = !p[i.id]; picked = p; }
    function clean(list) {
        if (running || !list.length) return;
        freed = 0; error = "";
        const own = list.filter(i => !i.root).map(i => i.id), sys = list.filter(i => i.root).map(i => i.id);
        picked = {};
        // the system's part asks for your password, so it is a job
        if (sys.length) {
            const by = { packages: ["paccache"], crashes: ["find"], logs: ["journalctl"], unused: ["pacman"] };
            let only = [];
            for (const s of sys) only = only.concat(by[s]);
            sysSize = sum(list.filter(i => i.root));
            Jobs.run("Clean up", ["python3", "-I", script, "system", ...sys], { only: only, tag: "clean" });
        }
        if (own.length) { work.command = ["python3", "-I", script, "remove", ...own]; work.running = true; }
    }
    property real sysSize: 0
    function gained(n) { freed += n; if (n) Score.add("swept", n); }

    Connections {
        target: Jobs
        function onEnded(job) {
            if (job.tag !== "clean") return;
            if (job.state === "done") root.gained(root.sysSize); else if (job.state === "failed") root.error = job.doing;
            soon.restart();
        }
    }
    Timer { id: soon; interval: 400; onTriggered: root.refresh() }
    Process {
        id: look
        command: ["python3", "-I", root.script, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                let d;
                try { d = JSON.parse(text); } catch (e) { return; }
                root.items = d.items; root.free = d.free; root.total = d.total; root.known = true;
            }
        }
    }
    Process {
        id: work
        property bool done: false
        onStarted: done = false
        stdout: SplitParser {
            onRead: line => {
                let m;
                try { m = JSON.parse(line); } catch (e) { return; }
                if (m.now) root.now = m.now;
                if (m.done) { work.done = true; root.gained(m.freed); if (m.error) root.error = m.error; }
            }
        }
        onExited: { root.now = ""; if (!done) root.error = "Stopped unexpectedly"; soon.restart(); }
    }
}
