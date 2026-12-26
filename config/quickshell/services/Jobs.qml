pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Installs and updates that run in the background (scripts/job.py). They go on when a window closes or the shell restarts.
Singleton {
    id: root
    property var list: []
    readonly property var open: list.filter(j => !j.end)
    readonly property bool busy: open.length > 0
    // what needs a look first: a question, then what runs, then the newest that ended
    readonly property var now: open.find(j => j.ask) ?? open.find(j => j.state === "running") ?? [...list].reverse().find(j => j.end && j.state !== "done") ?? open[0] ?? list[list.length - 1] ?? null
    readonly property var asking: open.find(j => j.doing === "Waiting for your password") ?? null
    property int shown: 0                  // windows that show the strip right now
    readonly property string script: Quickshell.shellPath("scripts/job.py")
    signal ended(var job)

    function has(tag) { return open.some(j => j.tag === tag); }
    // o: tag, dir, only (programs that may run as root)
    function run(title, cmd, o) { Quickshell.execDetached(["python3", "-I", script, "start", JSON.stringify(Object.assign({ title: title, cmd: cmd }, o ?? {}))]); }
    function install(title, packs, tag) { run(title, ["sudo", "pacman", "-S", "--needed", "--", ...packs], { only: ["pacman"], tag: tag ?? "packages" }); }
    // from the AUR: what is about to run is shown, then asked
    function aur(title, helper, pack, tag) { run(title, [helper, "-S", "--needed", ...(helper === "yay" ? ["--answerclean", "None", "--answerdiff", "All"] : []), pack], { only: ["pacman"], tag: tag ?? "packages" }); }
    function tell(...a) { Quickshell.execDetached(["python3", "-I", script, ...a]); }
    function answer(j, text) { tell("answer", j.id, text); }
    function stop(j) { tell("stop", j.id); }
    function again(j) { if (!j.job) return; clear(j); run(j.title, j.job.cmd, { tag: j.job.tag, dir: j.job.dir, only: j.job.only, ask: j.job.ask }); }
    readonly property var fixes: ({ unlock: "Repair", keys: "Repair", arch: "Update first", clean: "Make room" })
    function fix(j) {
        if (j.fix === "clean") { Shell.diskClean = true; Shell.disks = true; return; }
        clear(j);
        if (j.fix === "arch") Updates.install(["arch"]); else run("Repair", ["python3", "-I", Quickshell.shellPath("scripts/updates.py"), "repair", j.fix], { only: ["pacman", "rm"], tag: "updates" });
    }
    function clear(j) { tell("clear", j.id); }

    property var was: null
    function news(l) {
        const old = was; was = {}; for (const j of l) was[j.id] = j.end ? "end" : j.ask ? "ask" : "run";
        list = l;
        for (const j of l) {
            const before = old?.[j.id];
            if (j.end && before && before !== "end") { ended(j); if (!shown && j.state !== "stopped") say(j, j.state === "done" ? "Done" : "Did not work: " + j.doing); if (j.state === "done") sweep.restart(); }
            else if (j.ask && before !== "ask" && !shown) say(j, "Has a question: " + j.ask.text);
        }
        if (!old) sweep.restart();
    }
    function say(j, text) { teller.createObject(root, { command: ["notify-send", "-a", "Ararya Shell", "-i", "system-software-install", "-A", "open=Show", j.title, text.replace(/[<&]/g, " ")], running: true }); }
    Component { id: teller; Process { id: one; stdout: StdioCollector { onStreamFinished: { if (text.trim() === "open") Shell.updates = true; one.destroy(500); } } } }
    // what went well leaves by itself
    Timer { id: sweep; interval: 9000; onTriggered: { for (const j of root.list) if (j.state === "done" || j.state === "stopped") root.clear(j); } }
    Process {
        id: eye
        running: true
        command: ["setpriv", "--pdeathsig", "TERM", "python3", "-I", root.script, "watch"]
        stdout: SplitParser { onRead: l => { try { root.news(JSON.parse(l)); } catch (e) { console.warn("jobs:", e); } } }
        onExited: again.start()
    }
    Timer { id: again; interval: 3000; onTriggered: eye.running = true }
}
