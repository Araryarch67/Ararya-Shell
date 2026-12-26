pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// USB drives, memory cards and discs: notices them, opens them, and lets go of them safely (scripts/usb.py)
Singleton {
    id: root
    property var list: []
    property bool known: false                // the first look tells what was there already
    property string busy: ""                  // the drive or volume that is being worked on
    property string doing: ""                 // open, eject, unlock
    property string error: ""
    property string wrong: ""                 // where the error belongs
    readonly property string script: Quickshell.shellPath("scripts/usb.py")
    signal opened()

    function size(b) { const u = ["B", "KB", "MB", "GB", "TB"]; let i = 0; while (b >= 1000 && i < 4) { b /= 1000; i++; } return (b >= 100 || i < 3 ? Math.round(b) : b.toFixed(1)) + " " + u[i]; }
    function icon(d) { return d.kind === "disc" ? "album" : d.kind === "card" ? "sd_card" : "usb"; }
    function about(v) { return v.locked ? "Locked with a password" : v.free !== null && v.at ? `${size(v.free)} free of ${size(v.size)}` : size(v.size); }
    function refresh() { if (look.running) later = true; else look.running = true; }
    property bool later: false
    function open(v) { act("open", v.path); }
    function eject(d) { act("eject", d.path); }
    function unlock(v, word) { act("unlock", v.path, word); }
    function act(what, path, word) {
        if (work.running) return;
        error = ""; wrong = ""; busy = path; doing = what; work.word = word ?? "";
        work.command = ["python3", "-I", script, what, path]; work.running = true;
    }
    function news(l) {
        const old = list, fresh = known ? l.filter(d => !old.some(o => o.path === d.path && o.size === d.size)) : [];
        for (const d of old) if (!l.some(x => x.path === d.path)) hush(d);
        list = l; known = true;
        for (const d of fresh) arrived(d);
    }
    function hush(d) { for (const t of Notifs.history.concat(Notifs.list)) if (t.about === "usb:" + d.path) { t.leave(false); Notifs.forget(t); } }
    function arrived(d) {
        const v = d.vols[0], way = Config.s.usb;
        if (way === "quiet") return;
        if (way === "open" && v && !v.locked) { open(v); return; }
        const say = !d.vols.length ? "Nothing on it can be read. Ararya Disks can format it" : v.locked ? "It is locked with a password" : (d.vols.length > 1 ? d.vols.length + " parts, " : "") + size(d.size);
        teller.createObject(root, { drive: d, command: ["notify-send", "-a", "Ararya Shell", "-i", d.kind === "disc" ? "media-optical" : d.kind === "card" ? "media-flash" : "drive-removable-media-usb", "-h", "string:x-ararya-about:usb:" + d.path,
            "-A", d.vols.length ? v.locked ? "unlock=Unlock" : "open=Open" : "disks=Open Ararya Disks", "-A", "eject=Eject", d.name.replace(/[<&]/g, " "), say], running: true });
    }
    Component {
        id: teller
        Process {
            id: one
            property var drive
            stdout: StdioCollector { onStreamFinished: {
                const d = root.list.find(x => x.path === one.drive.path), a = text.trim();
                if (d && a === "open") root.open(d.vols[0]);
                else if (d && a === "eject") root.eject(d);
                else if (a === "unlock") Shell.show("usb");
                else if (a === "disks") Shell.disks = true;
                one.destroy(500);
            } }
        }
    }
    function say(title, text, bad) { Quickshell.execDetached(["notify-send", "-a", "Ararya Shell", "-i", "drive-removable-media-usb", ...(bad ? [] : ["-t", "5000"]), title.replace(/[<&]/g, " "), text.replace(/[<&]/g, " ")]); }

    Process {
        id: look
        running: true
        command: ["python3", "-I", root.script, "list"]
        stdout: StdioCollector { onStreamFinished: { try { const l = JSON.parse(text); if (Array.isArray(l)) root.news(l); } catch (e) { console.warn("usb:", e); } } }
        onExited: if (root.later) { root.later = false; Qt.callLater(root.refresh); }
    }
    Process {
        id: work
        property string word
        stdinEnabled: true
        onStarted: { if (word) write(word + "\n"); word = ""; stdinEnabled = false; }
        stdout: StdioCollector {
            onStreamFinished: {
                let r = {}; try { r = JSON.parse(text.trim().split("\n").pop()); } catch (e) { r = { error: "That did not work" }; }
                const what = root.doing, at = root.busy;
                root.busy = ""; root.doing = ""; root.error = r.error ?? ""; root.wrong = r.error ? at : "";
                if (r.error && Shell.open !== "usb") root.say(what === "eject" ? "It can not be removed yet" : "It could not be opened", r.error, true);
                else if (r.done && what === "eject") root.say("Safe to remove", r.name);
                if (r.done && what !== "eject") root.opened();
            }
        }
        onExited: { stdinEnabled = true; root.refresh(); }
    }
    // the kernel tells when something is plugged in; nothing is asked over and over
    Process {
        id: ear
        running: true
        command: ["setpriv", "--pdeathsig", "TERM", "stdbuf", "-oL", "udevadm", "monitor", "--udev", "--subsystem-match=block"]
        stdout: SplitParser { onRead: l => { if (/^UDEV\s+\[/.test(l) && !/\/(zram|ram)\d/.test(l)) soon.restart(); } }
        onExited: again.start()
    }
    Timer { id: again; interval: 10000; onTriggered: ear.running = true }
    Timer { id: soon; interval: 900; onTriggered: root.refresh() }
}
