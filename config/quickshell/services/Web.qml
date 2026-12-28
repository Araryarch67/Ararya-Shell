pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Sites, databases and mail of Ararya Dev (scripts/web.py). They run on their own, also when the shell restarts.
Singleton {
    id: root
    property var data: ({ on: false, need: [], plain: false, trusted: false, sites: [], services: [], parks: [], phps: [], php: "", limits: {}, groups: [], cron: [], kits: [], mails: 0, xdebug: false, auto: false, daily: false, apache: false, nginx: false, mise: false, pma: false, tunnel: false, legacy: false })
    property bool ready: false
    property string error: ""
    property string said: ""            // what a command left behind, a backup for example
    property string doing: ""           // the site or service something happens to
    readonly property bool busy: work.running
    property var line: []               // commands that wait their turn
    readonly property string script: Quickshell.shellPath("scripts/web.py")

    function refresh() { if (!look.running) look.running = true; }
    function run(args, about) { error = ""; said = ""; line = [...line, { args: args.map(String), about: about ?? "" }]; next(); }
    function next() {
        if (work.running || !line.length) return;
        const j = line[0]; line = line.slice(1); doing = j.about;
        work.command = ["python3", "-I", script, ...j.args]; work.running = true;
    }
    // for typing
    function term(args) { Quickshell.execDetached(DefaultApps.terminal(["python3", "-I", script, ...args])); }
    function job(title, args) { error = ""; Jobs.run(title, ["python3", "-I", script, ...args], { tag: "web", only: ["pacman", "tee", "systemctl", "trust", "rm", "mkdir", "install", "update-ca-certificates"] }); }
    // runs code of a project, so it never gets more rights than you have
    function plain(title, args) { error = ""; Jobs.run(title, ["python3", "-I", script, ...args], { tag: "web", plain: true }); }
    // the editor: your own choice, or what is there
    readonly property var editors: [{ name: "Neovim", cmd: "nvim" }, { name: "VS Code", cmd: "code" }, { name: "VSCodium", cmd: "codium" }, { name: "Cursor", cmd: "cursor" }, { name: "Zed", cmd: "zeditor" }, { name: "PhpStorm", cmd: "phpstorm" }]
    property var has: []
    Process { running: true; command: ["sh", "-c", 'for e; do command -v "$e" >/dev/null && echo "$e"; done', "sh", ...root.editors.map(e => e.cmd)]; stdout: StdioCollector { onStreamFinished: root.has = text.trim().split("\n") } }
    function code(dir) {
        const e = Config.s.devEditor;
        if (e && e !== "nvim" && has.includes(e)) Quickshell.execDetached({ command: [e, dir], workingDirectory: dir });
        else Quickshell.execDetached({ command: DefaultApps.terminal(["sh", "-c", 'command -v nvim >/dev/null && exec nvim . || exec "${EDITOR:-vim}" .']), workingDirectory: dir });
    }
    function setup(what) { job(what ? "Ararya Dev: " + what : "Setting up Ararya Dev", ["setup", ...(what ? [what] : [])]); }
    function trust(on) { job(on ? "Trusting your certificate" : "Taking the certificate back", [on ? "trust" : "untrust"]); }
    readonly property bool busyBelow: Jobs.has("web")          // the strip at the foot shows it
    Connections { target: Jobs; function onEnded(j) { if (j.tag === "web") root.refresh(); } }
    property var peek: null            // a database to show on the Services page: { engine, db }
    Process { id: look; command: ["python3", "-I", root.script, "state"]; stdout: StdioCollector { onStreamFinished: { try { const d = JSON.parse(text); if (d.error) root.error = d.error; else { root.data = d; root.ready = true; } } catch (e) {} } } }
    Process {
        id: work
        stdout: StdioCollector { id: got }
        onExited: {
            let m = { error: "Stopped unexpectedly" };
            try { m = JSON.parse(got.text); } catch (e) {}
            if (m.error) { root.error = m.error; root.line = []; } else if (m.kept) root.said = m.kept;
            root.doing = ""; root.refresh(); Qt.callLater(root.next);
        }
    }

    // a new site takes minutes: it goes on when the window closes
    property bool making: maker.running
    property string step: ""
    property var steps: []
    property var phases: []
    property string made: ""
    property string madeUrl: ""
    property string trouble: ""
    function make(args) { if (maker.running) return; step = "Getting ready"; steps = []; phases = [step]; made = ""; trouble = ""; maker.command = ["python3", "-I", script, ...args]; maker.running = true; }
    function unmake() { trouble = "Stopped"; maker.signal(2); }
    Process {
        id: maker
        stdout: SplitParser { onRead: l => { try { const m = JSON.parse(l); if (m.step) { root.step = m.step; root.phases = [...root.phases, m.step]; } if (m.line) root.steps = [...root.steps.slice(-60), m.line]; if (m.error) root.trouble = m.error; if (m.done) { root.made = m.name; root.madeUrl = m.url; } } catch (e) {} } }
        onExited: { if (!root.made && !root.trouble) root.trouble = "Stopped unexpectedly"; root.refresh(); }
    }

    // longer answers: a log, a mail, a table
    function look2(args, then) { asker.createObject(root, { command: ["python3", "-I", Quickshell.shellPath("scripts/dev.py"), ...args], then: then, running: true }); }      // projects
    function ask(args, then) { asker.createObject(root, { command: ["python3", "-I", script, ...args.map(String)], then: then, running: true }); }
    Component {
        id: asker
        Process {
            id: one
            property var then
            stdout: StdioCollector { onStreamFinished: { let d = { error: "No answer" }; try { d = JSON.parse(text); } catch (e) {} one.then(d); one.destroy(500); } }
        }
    }
}
