pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// The ways Ararya Runner opens a file: Wine, Proton, Android and Darling. Each is off until its owner turns it on, and nothing is fetched before that
Singleton {
    id: root
    property var info: ({ programs: [], ways: {}, helper: "", phones: [], rooms: {}, default: true, look: true, scale: 100, tricks: true, direct: false })
    property bool known: false
    property var now: ({})                 // what runs, by id
    property var trouble: ({})             // why turning on failed, by way
    property var google: null              // versions of Android and their sizes
    property int shown: 0                  // windows and pages that look at this now
    readonly property string script: Quickshell.shellPath("scripts/runner.py")
    readonly property var list: [
        { id: "wine", name: "Windows programs", ext: ".exe .msi", icon: "window", note: "Everyday programs and small tools, with Wine" },
        { id: "proton", name: "Windows games", ext: ".exe", icon: "stadia_controller", note: "Games, with the Proton that Steam uses" },
        { id: "android", name: "Android apps", ext: ".apk", icon: "android", note: "On a phone that lives in Ararya Emulator" },
        { id: "mac", name: "macOS apps", ext: ".dmg", icon: "laptop_mac", note: "With Darling. Many apps do not open yet" }]
    onShownChanged: if (shown > 0) refresh()

    function cmd(...a) { return ["env", "ARARYA_WINDOW=1", "python3", "-I", script, ...a]; }
    function on(way) { return !!info.ways[way]?.on; }
    function going(way) { const s = now["way-" + way]; return s && !s.end ? s : null; }
    function busy(way) { return !!going(way) || Jobs.has("runner-" + way) || waiting.some(q => q[0] === way) || (ask.running && ask.way === way); }
    function refresh() { reader.running = true; }
    function versions() { if (!google || google.error) sizes.running = true; }
    function say(way, words) { const t = Object.assign({}, trouble); t[way] = words; trouble = t; }

    // packages come first, as a job that asks for the password; when it went well, the rest follows by itself
    property var waiting: []
    property var after: ({})
    function turn(way, o) { say(way, ""); waiting = [...waiting, [way, "enable", JSON.stringify(o ?? {})]]; next(); }
    function off(way) { say(way, ""); waiting = [...waiting, [way, "disable", ""]]; next(); }
    function direct(v) { say("wine", ""); waiting = [...waiting, ["wine", "direct", v]]; next(); }
    function stop(way) { Quickshell.execDetached(cmd("stop", "way-" + way)); }
    function next() {
        if (ask.running || !waiting.length) return;
        const [way, what, o] = waiting[0]; ask.way = way; ask.what = what; ask.o = o;
        ask.command = what === "direct" ? cmd("direct", o) : what === "disable" ? cmd("disable", way) : cmd("enable", way, o);
        ask.running = true; waiting = waiting.slice(1);
    }
    function get(way, packs) {
        const name = "For " + list.find(w => w.id === way).name;
        if (packs[0] === "darling-bin") Jobs.aur(name, info.helper, "darling-bin", "runner-" + way); else Jobs.install(name, packs, "runner-" + way);
    }
    Process {
        id: ask
        property string way
        property string what
        property string o
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text.trim().split("\n").pop());
                    if (r.error) root.say(ask.way, r.error);
                    else if (r.needs) { root.after[ask.way] = [ask.way, ask.what, ask.o]; root.get(ask.way, r.needs); }
                } catch (e) { root.say(ask.way, "Stopped unexpectedly"); }
                root.refresh();
            }
        }
        onExited: Qt.callLater(root.next)
    }
    Connections {
        target: Jobs
        function onEnded(j) {
            if (!String(j.tag ?? "").startsWith("runner")) return;
            const way = j.tag.slice(7), then = root.after[way]; delete root.after[way];
            if (then && j.state === "done") { root.waiting = [...root.waiting, then]; root.next(); }
            else if (then && j.state !== "stopped") root.say(way, "The packages were not installed, so it stays off");
            root.refresh();
        }
    }
    Process { id: reader; command: root.cmd("list"); stdout: StdioCollector { onStreamFinished: { try { const r = JSON.parse(text.trim().split("\n").pop()); if (!r.error) { root.info = r; root.known = true; } } catch (e) {} } } }
    Process { id: sizes; command: ["python3", "-I", Quickshell.shellPath("scripts/android.py"), "list"]; stdout: StdioCollector { onStreamFinished: { try { root.google = JSON.parse(text); } catch (e) {} } } }
    Process {
        id: eye
        running: root.shown > 0
        command: ["setpriv", "--pdeathsig", "TERM", "python3", "-I", root.script, "watch"]
        stdout: SplitParser { onRead: l => { try { const was = root.now; root.now = JSON.parse(l); if (Object.values(root.now).some(s => s.end && !was[s.id]?.end)) root.refresh(); } catch (e) {} } }
    }
}
