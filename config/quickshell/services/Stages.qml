pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// Saved sets of windows and the workspaces they belong on (scripts/stages.py)
Singleton {
    id: root
    property var list: []
    property string doing: ""
    property string error: ""
    readonly property bool busy: work.running
    function refresh() { ask.running = true; }
    function run(what, name) {
        if (busy) return;
        doing = what; error = "";
        work.command = ["python3", "-I", Quickshell.shellPath("scripts/stages.py"), what, name];
        work.running = true;
    }
    Process {
        id: ask
        running: true
        command: ["python3", "-I", Quickshell.shellPath("scripts/stages.py"), "list"]
        stdout: StdioCollector { onStreamFinished: { try { root.list = JSON.parse(text); } catch (e) {} } }
    }
    Process {
        id: work
        stdout: StdioCollector { id: said }
        onExited: code => {
            try { const d = JSON.parse(said.text); root.error = d.error ?? ""; if (d.done && root.doing === "save") Score.add("stages"); } catch (e) { root.error = "Stopped unexpectedly"; }
            root.doing = "";
            root.refresh();
        }
    }
}
