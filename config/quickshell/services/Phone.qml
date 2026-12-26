pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services

// Phones through KDE Connect (scripts/phone.py). Off until you turn it on, because it listens on the network.
Singleton {
    id: root
    property var list: []
    property string name: ""             // how the phone sees this computer
    property bool missing: false
    property string error: ""
    property string note: ""
    readonly property bool on: Config.s.phone
    readonly property var near: list.filter(d => d.near && d.paired)
    readonly property string script: Quickshell.shellPath("scripts/phone.py")
    readonly property bool busy: job.running
    function set(v) { Config.s.phone = v; if (v) refresh(); else { list = []; run("off"); } }
    function refresh() { ask.running = true; }
    Connections { target: Jobs; function onEnded(j) { if (j.tag === "packages") root.refresh(); } }
    function run(what, args = []) {
        if (job.running) return;
        error = ""; note = "";
        job.what = what;
        job.command = ["python3", "-I", script, what, ...args];
        job.running = true;
    }
    Process {
        id: ask
        command: ["python3", "-I", root.script, "list"]
        stdout: StdioCollector { onStreamFinished: { try { const m = JSON.parse(text); root.missing = m.missing ?? false; if (!root.on) return; if (m.list) { root.list = m.list; root.name = m.name; } else if (m.error) root.error = m.error; } catch (e) {} } }
    }
    Process {
        id: job
        property string what: ""
        stdout: StdioCollector { id: said }
        onExited: {
            let m = { error: "Stopped unexpectedly" };
            try { m = JSON.parse(said.text); } catch (e) {}
            root.error = m.error ?? "";
            if (m.done) root.note = ({ send: m.sent === 1 ? "File on its way" : `${m.sent} files on their way`, clipboard: "Clipboard sent", text: "Sent. The phone shows it, or copies it", ring: "Ringing", pair: "Now accept it on the phone" })[job.what] ?? "";
            if (root.on) root.refresh();
        }
    }
    // starts KDE Connect with the shell; asks often only while someone looks
    Timer { interval: Shell.phone ? 3000 : 60000; running: root.on && !root.missing; repeat: true; triggeredOnStart: true; onTriggered: root.refresh() }
}
