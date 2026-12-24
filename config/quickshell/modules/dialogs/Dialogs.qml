import QtQuick
import Quickshell
import Quickshell.Io
import qs.components
import qs.config

// Windows the system asks for: choosing files, choosing an app, giving permission, "not responding".
// scripts/portal.py and scripts/bin/hyprland-dialog bring a question in a folder and wait there for the answer.
Scope {
    id: root
    property list<string> asks: []     // folders; what is in them: about
    property var about: ({})           // folder: { pid, q }
    function drop(at) { asks = asks.filter(a => a !== at); delete about[at]; }
    // a new one each time: one that gets another path still has the old text
    Component { id: reader; FileView { blockLoading: true; printErrors: false } }
    IpcHandler {
        target: "dialog"
        function ask(folder: string, pid: int): string {
            const file = reader.createObject(root, { path: folder + "/ask.json" });
            let q;
            try { q = JSON.parse(file.text()); } catch (e) { return "unreadable"; } finally { file.destroy(); }
            if (!["files", "apps", "access", "note"].includes(q.kind)) return "unknown";
            root.about[folder] = { pid, q };
            root.asks = root.asks.concat([folder]);
            return "ok";
        }
        function asking(folder: string): string { return root.asks.includes(folder) ? "yes" : "no"; }
        function drop(folder: string): void { root.drop(folder); }
    }
    Variants {
        model: root.asks
        Scope {
            id: one
            required property string modelData
            property int pid: 0
            property var q: ({})
            Component.onCompleted: { const a = root.about[modelData]; pid = a.pid; q = a.q; }
            property bool said: false
            // null: closed without choosing
            function say(answer) {
                if (said) return;
                said = true;
                out.setText(JSON.stringify(answer) + "\n");
                leave.start();
            }
            Timer { id: leave; interval: 300 * Config.speed + 30; onTriggered: root.drop(one.modelData) }
            FileView { id: out; path: one.modelData + "/answer"; atomicWrites: true; printErrors: false; preload: false }
            Process {
                running: one.pid > 0 && !one.said
                command: ["setpriv", "--pdeathsig", "TERM", "tail", "--pid=" + one.pid, "-f", "/dev/null"]
                onExited: if (!one.said) root.drop(one.modelData)
            }
            LazyLoader { active: one.q.kind === "files" && !one.said; FileWindow { q: one.q; onAnswer: a => one.say(a) } }
            LazyLoader { active: !!one.q.kind && one.q.kind !== "files"; AskCard { q: one.q; open: !one.said; onAnswer: a => one.say(a) } }
        }
    }
}
