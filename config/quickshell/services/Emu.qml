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
    property var virt: ({ installed: false, ready: false, group: false, steps: [] })
    function refresh() { ask.running = true; }
    function look() { virtual.running = true; }
    // packages and services, in the background
    function setup(what) { Jobs.run(({ setup: "Setting up virt-manager", off: "Turning virt-manager off", machines: "What machines need" })[what] ?? "Who may manage machines", ["python3", "-I", Quickshell.shellPath("scripts/virt.py"), what], { tag: "emu", only: ["pacman", "systemctl", "virsh", "gpasswd"] }); }
    Connections { target: Jobs; function onEnded(j) { if (j.tag === "emu") { root.refresh(); root.look(); } } }
    function run(cmd, name, more) {
        if (busy) return;
        error = ""; doing = name; what = cmd;
        work.command = ["python3", "-I", Quickshell.shellPath("scripts/emu.py"), cmd, name, ...(more ? [typeof more === "object" ? JSON.stringify(more) : String(more)] : [])];
        work.running = true;
    }
    function card(on) {
        if (busy) return;
        error = ""; doing = ""; what = "card";
        work.command = ["pkexec", "python3", "-I", Quickshell.shellPath("scripts/vfio.py"), ...(on ? ["on", data.card.at] : ["off"])];
        work.running = true;
    }
    // Android: what Google offers, and the download (scripts/android.py)
    property var droid: ({ sdk: "", versions: [], error: "", cards: [] })
    // how keys, mouse and gamepad play on it (scripts/pads.py)
    property var pads: ({ layouts: [], pads: [] })
    function controls() { hands.running = true; }
    function unpad(id) { forget.command = ["python3", "-I", Quickshell.shellPath("scripts/pads.py"), "remove", id]; forget.running = true; }
    Process { id: hands; command: ["python3", "-I", Quickshell.shellPath("scripts/pads.py"), "list"]; stdout: StdioCollector { onStreamFinished: { try { root.pads = JSON.parse(text); } catch (e) {} } } }
    Process { id: forget; onExited: root.controls() }
    property var load: ({ word: "", got: 0, total: 0 })
    readonly property bool loading: getter.running
    property var wanted: null           // the machine to make afterwards
    function versions() { offers.running = true; }
    function fetch(name, plan) {
        if (loading) return;
        error = ""; wanted = { name: name, plan: plan }; load = { word: "Asking Google", got: 0, total: 0 };
        getter.command = ["setpriv", "--pdeathsig", "TERM", "python3", "-I", Quickshell.shellPath("scripts/android.py"), "get", plan.api, "accept"];
        getter.running = true;
    }
    function unfetch() { wanted = null; getter.running = false; }
    Process { id: offers; command: ["python3", "-I", Quickshell.shellPath("scripts/android.py"), "list"]; stdout: StdioCollector { onStreamFinished: { try { root.droid = JSON.parse(text); } catch (e) {} } } }
    Process {
        id: getter
        property bool good: false
        onRunningChanged: if (running) good = false
        stdout: SplitParser { onRead: line => { try { const m = JSON.parse(line); if (m.error) root.error = m.error; else if (m.done) getter.good = true; else root.load = m; } catch (e) {} } }
        onExited: {
            const w = root.wanted; root.wanted = null; root.versions();
            if (getter.good && w) Qt.callLater(() => root.run("create", w.name, w.plan));
            else if (w && !root.error) root.error = "The download stopped unexpectedly";
        }
    }
    Component.onCompleted: { refresh(); look(); }
    Timer { running: root.running.length > 0; interval: 5000; repeat: true; onTriggered: if (!root.busy) root.refresh() }
    Process {
        id: ask
        command: ["python3", "-I", Quickshell.shellPath("scripts/emu.py"), "list"]
        stdout: StdioCollector { onStreamFinished: { try { root.data = JSON.parse(text); root.ready = true; } catch (e) {} } }
    }
    Process {
        id: virtual
        command: ["python3", "-I", Quickshell.shellPath("scripts/virt.py"), "state"]
        stdout: StdioCollector { onStreamFinished: { try { const v = JSON.parse(text); if (JSON.stringify(v) !== JSON.stringify(root.virt)) root.virt = v; } catch (e) {} } }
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
