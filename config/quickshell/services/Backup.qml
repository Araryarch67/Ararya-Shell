pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services

// Encrypted backups to another disk (scripts/backup.py). Runs every day by itself when the disk is there.
Singleton {
    id: root
    property var data: ({ restic: true, set: false, disks: [], disk: null, items: [], last: 0, size: 0, error: "", name: "" })
    property bool known: false
    readonly property bool here: !!data.disk?.at
    readonly property bool running: work.running
    readonly property bool busy: job.running || work.running
    property real part: 0
    property bool tidy: false
    property string error: ""
    property string doing: ""             // setup, mount, restore, files, leave
    property var result: ({})
    signal finished(string what, var m)
    readonly property string script: Quickshell.shellPath("scripts/backup.py")
    function size(b) { return Updates.size(b); }
    function refresh() { ask.running = true; }
    Connections { target: Jobs; function onEnded(j) { if (j.tag === "packages") root.refresh(); } }
    function run() {
        if (busy || !data.set) return;
        error = ""; part = 0; tidy = false; result = {};
        work.running = true;
    }
    function go(what, args = [], secret = "") {
        if (job.running || work.running) return;
        error = ""; doing = what;
        job.secret = secret;
        job.command = ["python3", "-I", script, what, ...args];
        job.running = true;
    }
    Process {
        id: ask
        running: true
        command: ["python3", "-I", root.script, "state"]
        stdout: StdioCollector { onStreamFinished: { try { root.data = JSON.parse(text); root.known = true; root.look(); } catch (e) {} } }
    }
    Process {
        id: work
        command: ["systemd-inhibit", "--what=sleep:shutdown", "--who=Ararya Backup", "--why=A backup is running", "--mode=block", "setpriv", "--pdeathsig", "TERM", "python3", "-I", root.script, "run"]
        stdout: SplitParser {
            onRead: line => {
                let m = {}; try { m = JSON.parse(line); } catch (e) { return; }
                if (m.part !== undefined) { root.part = m.part; root.tidy = m.tidy ?? false; } else root.result = m;
            }
        }
        onExited: {
            const m = root.result;
            root.error = m.error ?? (m.done ? "" : "Stopped unexpectedly");
            if (m.done) {
                Score.add("backups");
                Quickshell.execDetached(["notify-send", "-a", "Ararya Backup", "Backup finished", `${root.size(m.added)} of new things` + (m.skipped ? `. ${m.skipped} files could not be read` : "")]);
            } else Quickshell.execDetached(["notify-send", "-u", "critical", "-a", "Ararya Backup", "Backup failed", root.error]);
            root.tried = Date.now();
            root.refresh();
        }
    }
    Process {
        id: job
        property string secret: ""
        stdinEnabled: true
        stdout: StdioCollector { id: said }
        onStarted: { if (secret) write(secret + "\n"); secret = ""; }
        onExited: {
            let m = { error: "Stopped unexpectedly" };
            try { m = JSON.parse(said.text); } catch (e) {}
            const what = root.doing;
            root.error = m.error ?? ""; root.doing = "";
            root.finished(what, m);
            if (what !== "files" && what !== "find" && what !== "key") root.refresh();
            if (what === "setup" && m.done) Qt.callLater(root.run);
        }
    }
    // every day; a disk that was just plugged in is opened once
    property real tried: 0
    property bool opened: false
    property bool letGo: false             // ejected here, so it is not opened again
    function eject() { if (busy) return; letGo = true; go("eject"); }
    property real nagged: 0
    function look() {
        const d = data.disk;
        if (!data.set || !Config.s.backupAuto) return;
        if (!d) { opened = false; letGo = false; }
        else if (!d.at) { if (d.away && !opened && !busy && !letGo) { opened = true; go("mount", [d.uuid]); } return; }
        const now = Date.now(), age = now - data.last * 1000;
        if (d && age > 20 * 3600000 && now - tried > 2 * 3600000 && !(Sys.hasBattery && !Sys.plugged && Sys.battery < 30)) { tried = now; run(); }
        else if (!d && data.last && age > 7 * 86400000 && now - nagged > 3 * 86400000) {
            nagged = now;
            Quickshell.execDetached(["notify-send", "-a", "Ararya Backup", "It has been a while", `The last backup is ${Math.floor(age / 86400000)} days old. Connect ${data.name} to make a new one.`]);
        }
    }
    Timer { interval: Shell.backup ? 5000 : 120000; running: root.data.set || Shell.backup; repeat: true; onTriggered: if (!root.busy) root.refresh() }
}
