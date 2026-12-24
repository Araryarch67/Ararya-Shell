pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Snapshots of the system (scripts/restore.py). Outlives the window.
Singleton {
    id: root
    property var data: ({ items: [], on: false, why: "", pending: false, went: 0, to: 0 })
    property string error: ""
    property string doing: ""          // on, off, make, delete, restore
    readonly property bool busy: work.running
    readonly property string script: Quickshell.shellPath("scripts/restore.py")
    function refresh() { ask.running = true; }
    function run(what, arg = "") {
        if (busy) return;
        error = ""; doing = what;
        work.command = ["pkexec", "python3", "-I", script, what, arg];
        work.running = true;
    }
    Process {
        id: ask
        running: true
        command: ["python3", "-I", root.script, "list"]
        stdout: StdioCollector { onStreamFinished: { try { root.data = JSON.parse(text); } catch (e) {} } }
    }
    Process {
        id: work
        stdout: StdioCollector { id: said }
        onExited: code => {
            let m = {};
            try { m = JSON.parse(said.text.trim().split("\n").pop()); } catch (e) {}
            root.error = m.error ?? (m.done ? "" : code === 126 || code === 127 ? "Not authorised. Nothing was changed" : "Stopped unexpectedly");
            root.doing = "";
            root.refresh();
        }
    }
}
