pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Disks and partitions, the plan of changes, and carrying it out (scripts/disks.py).
// Lives apart from the window, so closing that never interrupts work on a disk.
Singleton {
    id: root
    property var disks: []
    property var make: []             // filesystems this computer can create
    property string path: ""          // chosen disk
    property var well: ({})           // how healthy each one says it is
    readonly property var state: well[path] ?? null
    property var ops: []              // planned, nothing is written before apply()
    property bool running: false
    property bool finished: false
    property int step: -1
    property string error: ""
    readonly property string script: Quickshell.shellPath("scripts/disks.py")
    readonly property var disk: disks.find(d => d.path === path) ?? null
    readonly property int mib: 2048
    readonly property var view: plan(disk, ops)          // the disk as it will be

    function refresh() { if (!running) look.running = true; }
    // changes planned for one disk wait there while you look at another
    property var kept: ({})
    property string note: ""
    function pick(p) { if (running || p === path) return; const k = Object.assign({}, kept); k[path] = ops; clear(); note = ""; path = p; ops = k[p] ?? []; k[p] = []; kept = k; }
    function add(list) { finished = false; error = ""; ops = [...ops, ...list]; }
    function undo() { ops = ops.slice(0, -1 * (ops[ops.length - 1]?.group ?? 1)); }
    function clear() { if (running) return; ops = []; finished = false; error = ""; step = -1; }
    function apply() {
        if (running || !ops.length) return;
        error = ""; step = -1; finished = false; running = true; note = "";
        // the computer must not go to sleep or switch off half way
        work.command = ["systemd-inhibit", "--what=sleep:shutdown:idle:handle-lid-switch", "--who=Ararya Disks", "--why=Partitions are being changed", "pkexec", "python3", "-I", script, "apply", JSON.stringify({ disk: Object.assign({}, disk, { health: undefined }), ops: ops.map(o => ({ do: o.do, n: o.n, fs: o.fs, label: o.label, start: o.start, size: o.size })) })];
        work.running = true;
    }

    // parts and free space in order, after the planned steps
    function plan(d, steps) {
        if (!d) return [];
        let parts = d.parts.map(p => Object.assign({ key: "p" + p.n, kind: "part" }, p));
        steps.forEach((o, i) => {
            if (o.do === "delete") parts = parts.filter(p => p.n !== o.n);
            else if (o.do === "create") parts.push({ key: "c" + o.start, kind: "part", n: 0, start: o.start, size: o.size, fs: o.fs, label: o.label, used: null, mounts: [], lock: "", grows: false, fresh: true });
            else parts = parts.map(p => p.n !== o.n ? p : Object.assign({}, p, o.do === "grow" ? { size: o.size, changed: true } : { fs: o.fs, label: o.label, used: null, changed: true, grows: /btrfs|ext|xfs/.test(o.fs) }));
        });
        parts.sort((a, b) => a.start - b.start);
        const out = [];
        let at = d.first;
        const gap = to => {
            const from = Math.ceil(at / mib) * mib, size = Math.floor(to / mib) * mib - from;
            if (size >= 8 * mib) out.push({ key: "f" + from, kind: "free", start: from, size, label: "Free space", fs: "" });
        };
        for (const p of parts) { gap(p.start); out.push(p); at = p.start + p.size; }
        gap(d.last);
        return out;
    }
    // how far a partition could reach to the right, in sectors
    function reach(p) {
        const next = view.find(x => x.kind === "part" && x.start > p.start);
        const end = Math.floor(Math.min(next ? next.start : disk.last, disk.last) / mib) * mib;
        return end - p.start;
    }
    // the partition directly in front of p, if p's space can go to it
    function host(p) {
        const parts = view.filter(x => x.kind === "part"), i = parts.findIndex(x => x.key === p.key), h = parts[i - 1];
        return h && h.grows && !h.fresh && p.start - (h.start + h.size) < 8 * mib ? h : null;
    }
    // ---- open and close partitions: until the computer is switched off, or at every start
    property string hand: ""            // the partition that is being worked on
    property string handOf: ""          // the one the message is about
    property string handError: ""
    property bool dirty: false          // Windows did not shut down completely: only for reading
    signal opened(string at)
    function use(what, p, more, word) {
        if (use_.running || running) return;
        hand = p.path; handOf = p.path; handError = ""; dirty = false; use_.word = word ?? ""; use_.show = what === "mount" || what === "unlock";
        use_.command = [...(what === "always" ? ["pkexec"] : []), "python3", "-I", script, what, p.path, ...(more ? [more] : [])]; use_.running = true;
    }
    Process {
        id: use_
        property string word
        property bool show
        stdinEnabled: true
        onStarted: { if (word) write(word + "\n"); word = ""; stdinEnabled = false; }
        stdout: StdioCollector { id: heard }
        onExited: code => {
            let r = {}; try { r = JSON.parse(heard.text.trim().split("\n").pop()); } catch (e) { r = { error: code === 126 || code === 127 ? "Not authorised. Nothing was changed" : "That did not work" }; }
            stdinEnabled = true; root.hand = ""; root.handError = r.error ?? ""; root.dirty = r.dirty ?? false;
            if (r.at && show) root.opened(r.at);
            root.refresh(); Usb.refresh();
        }
    }
    function human(sectors) {
        const b = sectors * 512, u = ["B", "KB", "MB", "GB", "TB"];
        let i = 0, v = b;
        while (v >= 1024 && i < 4) { v /= 1024; i++; }
        return (v >= 100 || i < 2 ? Math.round(v) : v.toFixed(1)) + " " + u[i];
    }
    function name(p) { return p.label || (p.fs ? p.fs.toUpperCase() : "Partition " + p.n); }

    Process {
        id: look
        command: ["python3", "-I", root.script, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                let d;
                try { d = JSON.parse(text); } catch (e) { return; }
                root.make = d.make; const well = {}; for (const x of d.disks) { well[x.path] = x.health; delete x.health; } root.well = well;
                if (JSON.stringify(d.disks) === JSON.stringify(root.disks)) return;
                const old = JSON.stringify(root.disk?.parts);
                root.disks = d.disks;
                if (!root.disk) { root.ops = []; root.path = d.disks[0]?.path ?? ""; }
                else if (JSON.stringify(root.disk.parts.map(p => [p.n, p.start, p.size, p.uuid])) !== JSON.stringify(JSON.parse(old ?? "[]").map(p => [p.n, p.start, p.size, p.uuid])) && !root.finished) { if (root.ops.length) root.note = "This disk changed in the meantime, so the planned changes were dropped"; root.ops = []; }
            }
        }
    }
    Process {
        id: work
        stdout: SplitParser {
            onRead: line => {
                let m;
                try { m = JSON.parse(line); } catch (e) { return; }
                if (m.error) root.error = m.error + (m.detail ? "\n" + m.detail : "") + (root.step >= 0 ? "\n\nHow the disk was divided before is kept in /var/backups/ararya-disks" : "");
                else if (m.done) root.finished = true;
                else if (m.state === "run") root.step = m.step;
                else if (m.state === "ok") root.step = m.step + 1;
            }
        }
        onExited: code => {
            root.running = false;
            if (!root.finished && !root.error) root.error = code === 126 || code === 127 ? "Not authorised. Nothing was changed" : "Stopped unexpectedly";
            if (root.finished || root.step >= 0) root.ops = [];
            root.refresh();
        }
    }
}
