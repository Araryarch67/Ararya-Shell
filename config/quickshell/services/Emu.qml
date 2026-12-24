pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Virtual machines (scripts/emu.py). They run on their own, also when the shell restarts.
Singleton {
    id: root
    property var data: ({ machines: [], isos: [], card: { state: "none", why: "", name: "", planned: false }, missing: [], kvm: true, ram: 8e9, free: 4e9, cpus: 4, room: 1e11 })
    property bool ready: false
    property string error: ""
    property string doing: ""           // the machine something happens to
    property string what: ""
    readonly property bool busy: work.running
    readonly property var running: data.machines.filter(m => m.on)
    signal done(string what, string name)
    function refresh() { ask.running = true; }
    function run(cmd, name, more) {
        if (busy) return;
        error = ""; doing = name; what = cmd;
        work.command = ["python3", "-I", Quickshell.shellPath("scripts/emu.py"), cmd, name, ...(more ? [JSON.stringify(more)] : [])];
        work.running = true;
    }
    function card(on) {
        if (busy) return;
        error = ""; doing = ""; what = "card";
        work.command = ["pkexec", "python3", "-I", Quickshell.shellPath("scripts/vfio.py"), ...(on ? ["on", data.card.at] : ["off"])];
        work.running = true;
    }
    Component.onCompleted: refresh()
    Timer { running: root.running.length > 0; interval: 5000; repeat: true; onTriggered: if (!root.busy) root.refresh() }
    Process {
        id: ask
        command: ["python3", "-I", Quickshell.shellPath("scripts/emu.py"), "list"]
        stdout: StdioCollector { onStreamFinished: { try { root.data = JSON.parse(text); root.ready = true; } catch (e) {} } }
    }
    Process {
        id: work
        stdout: StdioCollector { id: said }
        onExited: code => {
            let m = {};
            try { m = JSON.parse(said.text.trim().split("\n").pop()); } catch (e) {}
            root.error = m.error ?? (m.done ? "" : code === 126 || code === 127 ? "Not authorised. Nothing was changed" : "Stopped unexpectedly");
            const [w, n] = [root.what, root.doing];
            root.doing = ""; root.what = "";
            root.refresh();
            if (!root.error) Qt.callLater(() => root.done(w, n));     // once it is no longer busy
        }
    }
}
