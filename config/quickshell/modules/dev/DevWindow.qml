import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.components
import qs.services
import qs.modules.apps
import qs.modules.disks
import qs.modules.settings

// Ararya Dev: sites with PHP and databases, other servers that are running, and recent projects
AppWindow {
    id: win
    title: "Ararya Dev"
    onQuit: Shell.dev = false
    property var servers: []
    property var projects: []
    property bool all: false
    property bool ready: false
    readonly property var mine: servers.filter(s => s.project !== "")
    property bool fresh: false          // the form for a new site is in front
    heading: [
        Field { id: wish; width: 330; implicitHeight: 38; radius: 19; color: Theme.card; hint: "Ask the AI, or tell it what to do"; onSent: if (text.trim()) { Shell.help("In Ararya Dev: " + text.trim()); text = ""; } },
        IconButton { implicitWidth: 38; implicitHeight: 38; color: Theme.card; icon: "auto_awesome"; onClicked: { if (wish.text.trim()) wish.sent(); else Shell.help("Look at my sites in Ararya Dev: what runs, what is broken according to the logs, and what I could do next."); } }
    ]
    pages: [{ name: "Sites", title: fresh ? "New site" : "Sites", icon: "language", badge: Web.data.on ? Web.data.sites.filter(s => !s.off && (!s.app || s.running.includes("app"))).length : 0, body: sites }, { name: "Services", icon: "database", badge: Web.data.services.filter(s => s.on).length, body: services }, { name: "Mail", icon: "mail", badge: Web.data.mails, body: mail }, { name: "Settings", icon: "tune", body: php },
        { name: "Open ports", part: "Everything else", icon: "dns", badge: mine.length, body: ports }, { name: "Projects", icon: "folder_code", body: work }, { name: "Clean up", icon: "cleaning_services", body: clean }]
    wide: 1080; tall: 720
    Component { id: sites; Sites { making: win.fresh; onForm: on => win.fresh = on; onTables: win.page = 1 } }
    Component { id: services; Services {} }
    Component { id: mail; Mail {} }
    Component { id: php; Php {} }
    Component.onCompleted: Web.refresh()
    Timer { running: win.page < 4; interval: 4000; repeat: true; onTriggered: if (!Web.busy) Web.refresh() }
    mood: page < 4 ? (Web.error ? "worry" : Web.busy || Web.making ? "work" : Web.data.on ? "happy" : "idle") : page === 6 ? (sweep.running ? "work" : freed > 0 ? "happy" : "idle") : mine.length ? "work" : "idle"
    says: page < 4 ? (Web.busyBelow ? "I am on it! Look down there." : Web.error ? "That did not work. The reason is up there." : Web.making ? "Building! Mind the bricks." : Web.ready && Web.data.need.length ? "I need a few tools first. Start with step 1."
            : [fresh ? "A new machine? Pick a front and give it a name." : "Every folder is a machine, and every machine has its own door.", "The engine room. Only start what you need.", "Letters that never leave the arcade.", "Knobs and dials. The defaults are good."][page])
        : page === 6 ? (sweep.running ? "Sweeping. Mind the dust!" : look.running && !junk.length ? "Looking behind the machines" : freed > 0 ? `Swept away ${human(freed)}. Look at all that room!` : junk.length ? `There is ${human(junk.reduce((n, j) => n + j.size, 0))} of packages and builds back here. All of it can be made again.` : "Not a speck of dust.")
        : page === 5 ? "Pick a project and I turn on the light at the workbench." : mine.length ? `${mine.length === 1 ? "One server is" : mine.length + " servers are"} humming on the workbench.` : "The workbench is clear. Start a dev server and it shows up here."
    function ago(t) { const s = Date.now() / 1000 - t; return s < 3600 ? Math.max(1, Math.floor(s / 60)) + " min ago" : s < 86400 ? Math.floor(s / 3600) + " h ago" : Math.floor(s / 86400) + " d ago"; }
    // folders that can be made again (scripts/clean.py)
    property var junk: []
    property var picked: ({})
    property real freed: 0
    property string trouble: ""
    readonly property var chosen: junk.filter(j => picked[j.path] && !j.used)
    function human(b) { return b >= 1e9 ? (b / 1e9).toFixed(1) + " GB" : Math.round(b / 1e6) + " MB"; }
    function pick(list, on) { const p = Object.assign({}, picked); for (const j of list) if (!j.used) p[j.path] = on; picked = p; }
    onPageChanged: { Web.error = ""; Web.said = ""; sweepLook(); }
    function sweepLook() { if (page === 6 && !sweep.running) { freed = 0; trouble = ""; look.running = true; } }
    Process {
        id: look
        command: ["python3", "-I", Quickshell.shellPath("scripts/clean.py"), "list"]
        stdout: StdioCollector { onStreamFinished: { try { win.junk = JSON.parse(text); } catch (e) {} } }
    }
    Process {
        id: sweep
        stdout: StdioCollector { id: swept }
        onExited: {
            let m = { freed: 0, error: "Stopped unexpectedly" };
            try { m = JSON.parse(swept.text); } catch (e) {}
            win.freed = m.freed; if (m.freed) Score.add("swept", m.freed); win.trouble = m.error; win.picked = {}; look.running = true;
        }
    }
    function term(dir, cmd) { Quickshell.execDetached({ command: DefaultApps.terminal(cmd), workingDirectory: dir }); }
    Process {
        id: full
        running: true
        command: ["python3", "-I", Quickshell.shellPath("scripts/dev.py")]
        stdout: StdioCollector { onStreamFinished: { try { const d = JSON.parse(text); win.servers = d.servers; win.projects = d.projects; } catch (e) {} win.ready = true; } }
    }
    Process {
        id: quick
        command: ["python3", "-I", Quickshell.shellPath("scripts/dev.py"), "servers"]
        stdout: StdioCollector { onStreamFinished: { try { win.servers = JSON.parse(text).servers; } catch (e) {} } }
    }
    Timer { running: win.ready; interval: 2000; repeat: true; onTriggered: quick.running = true }

    Component {
        id: ports
        Item {
            Chips { id: which; options: [{ name: "My projects", value: false }, { name: "Everything that listens", value: true }]; value: win.all; onPicked: v => win.all = v }
            ListView {
                id: list
                anchors { top: which.bottom; topMargin: 16; bottom: parent.bottom; left: parent.left; right: parent.right }
                clip: true; spacing: 8; boundsBehavior: Flickable.StopAtBounds
                model: ScriptModel { values: (win.all ? win.servers : win.mine).map(s => Object.assign({ key: s.port + ":" + s.pid }, s)); objectProp: "key" }
                displaced: Transition { Anim { property: "y" } }
                remove: Transition { Anim { property: "opacity"; to: 0; type: Anim.Effects } Anim { property: "x"; to: 80; type: Anim.Effects } }
                delegate: Rectangle {
                    id: one
                    required property var modelData
                    required property int index
                    property bool asked: false
                    width: list.width; height: 74; radius: 22; color: Theme.card
                    Enter { of: one; order: one.index; dy: 30 }
                    Label { id: port; x: 22; width: 92; anchors.verticalCenter: parent.verticalCenter; text: one.modelData.port; bold: true; color: one.modelData.project ? Theme.accent : Theme.variant; font.pixelSize: Theme.px(24) }
                    Column {
                        anchors { left: port.right; leftMargin: 14; right: act.left; rightMargin: 12; verticalCenter: parent.verticalCenter } spacing: 2
                        Label { width: parent.width; elide: Text.ElideRight; text: one.modelData.project || one.modelData.app; font.pixelSize: Theme.px(14) }
                        Label { width: parent.width; elide: Text.ElideRight; color: Theme.dim; font.pixelSize: Theme.px(12); text: one.modelData.cmd + (one.modelData.open ? "  \u00b7  Reachable from your network" : "") }
                    }
                    Row {
                        id: act
                        anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } spacing: 8
                        Btn { visible: one.modelData.project !== ""; icon: "open_in_new"; word: "Open"; onClicked: Qt.openUrlExternally("http://localhost:" + one.modelData.port) }
                        // start time is compared too, so a reused number never hits something else
                        Btn { icon: "stop_circle"; danger: one.asked; word: one.asked ? "Force stop" : "Stop"
                            onClicked: { Quickshell.execDetached(["sh", "-c", '[ "$(sed "s/.*) //" /proc/$1/stat | cut -d" " -f20)" = "$2" ] && kill "$3" "$1"', "sh", String(one.modelData.pid), one.modelData.start, one.asked ? "-KILL" : "-TERM"]); one.asked = true; } }
                    }
                }
            }
            Column {
                anchors.centerIn: parent; spacing: 24
                visible: list.count === 0 && win.ready
                Rara { anchors.horizontalCenter: parent.horizontalCenter; size: 96 }
                Label { anchors.horizontalCenter: parent.horizontalCenter; text: "No servers running"; color: Theme.dim }
            }
        }
    }
    property var going: null               // a project on its way to the Trash: what the list knows, and what would be lost
    property string wrong: ""
    property string away: ""
    function part(p) { wrong = ""; away = ""; going = { p: p, a: null }; Web.look2(["about", p.dir], a => { if (win.going?.p.dir !== p.dir) return; if (a.error) { win.wrong = a.error; win.going = null; } else win.going = { p: p, a: a }; }); }
    function lost(a) {
        const n = (c, w) => c + " " + w + (c === 1 ? "" : "s"), l = [];
        if (a.changed) l.push(n(a.changed, "file") + " with changes you did not commit");
        if (a.only) l.push(n(a.only, "commit") + (a.remote ? " that " + (a.only === 1 ? "is" : "are") + " on no server" : ", and there is no copy on a server"));
        if (a.stash) l.push(n(a.stash, "stash").replace("stashs", "stashes"));
        if (a.copies) l.push(n(a.copies, "worktree") + " elsewhere that " + (a.copies === 1 ? "needs" : "need") + " it");
        if (!a.git) l.push("no Git, so this folder is the only copy I know of");
        return l;
    }
    Component {
        id: work
        Item {
            Rectangle {
                id: bye
                readonly property var g: win.going
                readonly property var l: g?.a ? win.lost(g.a) : []
                readonly property bool runs: (g?.a?.runs.length ?? 0) > 0
                anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
                visible: !!g || win.wrong !== "" || win.away !== ""; height: visible ? Math.max(74, facts.implicitHeight + 32) : 0; radius: 24; color: Theme.selected
                Column {
                    id: facts
                    anchors { left: parent.left; leftMargin: 22; right: ways.left; rightMargin: 14; verticalCenter: parent.verticalCenter } spacing: 4
                    Label { width: parent.width; elide: Text.ElideRight; bold: true; color: Theme.selectedText; text: bye.g ? `Move ${bye.g.p.name} to the Trash?` : win.wrong ? "That did not work" : win.away + " is in the Trash" }
                    Label { width: parent.width; wrapMode: Text.Wrap; color: Theme.selectedText; opacity: 0.85; font.pixelSize: Theme.px(12)
                        text: !bye.g ? (win.wrong || "You can take it back from there") : !bye.g.a ? "Looking at what is in it" : bye.runs ? "Still running in it: " + bye.g.a.runs.join(", ") + (Web.data.sites.some(s => s.dir === bye.g.p.dir) ? ". It is stopped first" : ". Stop that first, under Open ports") : (bye.l.length ? "Goes with it: " + bye.l.join(", ") + ". " : "Everything is committed and on a server. ") + (bye.g.a.size < 1e6 ? "Less than 1 MB" : win.human(bye.g.a.size)) + ". Its database stays" }
                }
                Row {
                    id: ways
                    anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter } spacing: 8
                    Btn { implicitHeight: 38; radius: 19; word: bye.g ? "Keep it" : "Close"; onClicked: { win.going = null; win.wrong = ""; win.away = ""; } }
                    HoldButton { visible: !!bye.g?.a; implicitHeight: 38; icon: "delete"; word: "Hold to move"; onHeld: { fill = 0; const p = bye.g.p; win.going = null; Web.look2(["trash", p.dir], r => { if (r.error) win.wrong = r.error; else { win.away = p.name; win.projects = win.projects.filter(x => x.dir !== p.dir); } full.running = true; Web.refresh(); }); } }
                }
            }
            Field { id: find; width: parent.width; implicitHeight: 40; radius: 20; hint: "Search projects" }
            ListView {
                id: shelf
                anchors { top: find.bottom; topMargin: 12; bottom: bye.visible ? bye.top : parent.bottom; bottomMargin: bye.visible ? 12 : 0; left: parent.left; right: parent.right }
                clip: true; spacing: 8; boundsBehavior: Flickable.StopAtBounds
                model: win.projects.filter(p => (p.name + p.kind).toLowerCase().includes(find.text.trim().toLowerCase()))
                delegate: Rectangle {
                    id: job
                    required property var modelData
                    required property int index
                    width: shelf.width; height: 74; radius: 22; color: Theme.card
                    Enter { of: job; order: job.index; dy: 30 }
                    Rectangle { x: 16; anchors.verticalCenter: parent.verticalCenter; width: 42; height: 42; radius: 14; color: Theme.surface; Brand { anchors.centerIn: parent; of: job.modelData.kind; other: "folder"; size: 22 } }
                    Column {
                        anchors { left: parent.left; leftMargin: 74; right: does.left; rightMargin: 12; verticalCenter: parent.verticalCenter } spacing: 2
                        Label { width: parent.width; elide: Text.ElideRight; text: job.modelData.name; bold: true; font.pixelSize: Theme.px(14) }
                        Label { width: parent.width; elide: Text.ElideRight; color: Theme.dim; font.pixelSize: Theme.px(12); text: [job.modelData.kind, job.modelData.branch, job.modelData.short, win.ago(job.modelData.time)].filter(x => x).join("  \u00b7  ") }
                    }
                    Row {
                        id: does
                        anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } spacing: 6
                        IconButton { implicitWidth: 38; implicitHeight: 38; color: Theme.surface; icon: "terminal"; onClicked: win.term(job.modelData.dir, [Quickshell.env("SHELL") || "sh"]) }
                        IconButton { implicitWidth: 38; implicitHeight: 38; color: Theme.surface; icon: "folder_open"; onClicked: Quickshell.execDetached(["xdg-open", job.modelData.dir]) }
                        IconButton { implicitWidth: 38; implicitHeight: 38; color: Theme.surface; icon: "delete"; onClicked: win.part(job.modelData) }
                        Btn { visible: job.modelData.web && !Web.data.sites.some(s => s.dir === job.modelData.dir); implicitHeight: 38; radius: 19; icon: "language"; word: "Add to Sites"; onClicked: { Web.run(["link", job.modelData.name, job.modelData.dir]); win.page = 0; } }
                        Btn { implicitHeight: 38; radius: 19; main: true; icon: "edit"; word: "Edit"; onClicked: { win.term(job.modelData.dir, ["sh", "-c", 'command -v nvim >/dev/null && exec nvim . || exec "${EDITOR:-vim}" .']); win.quit(); } }
                    }
                }
            }
        }
    }
    Component {
        id: clean
        Item {
            id: yard
            property string kind: "all"
            readonly property var seen: win.junk.filter(j => kind === "all" || (kind === "cache") === j.cache)
            readonly property var old: seen.filter(j => !j.cache && !j.used && Date.now() / 1000 - j.time > 30 * 86400)
            Chips { id: what; options: [{ name: "Everything", value: "all" }, { name: "Projects", value: "project" }, { name: "Shared downloads", value: "cache" }]; value: yard.kind; onPicked: v => yard.kind = v }
            Btn {
                anchors { right: parent.right; verticalCenter: what.verticalCenter }
                visible: yard.old.length > 0; icon: "event_busy"; word: "Pick unused for a month"; onClicked: win.pick(yard.old, true)
            }
            ListView {
                id: heap
                anchors { top: what.bottom; topMargin: 14; bottom: foot.top; bottomMargin: 12; left: parent.left; right: parent.right }
                clip: true; spacing: 8; boundsBehavior: Flickable.StopAtBounds
                model: ScriptModel { values: yard.seen; objectProp: "path" }
                displaced: Transition { Anim { property: "y" } }
                remove: Transition { Anim { property: "opacity"; to: 0; type: Anim.Effects } Anim { property: "x"; to: 80; type: Anim.Effects } }
                delegate: Rectangle {
                    id: bit
                    required property var modelData
                    required property int index
                    readonly property bool on: !!win.picked[modelData.path] && !modelData.used
                    width: heap.width; height: 66; radius: 20; color: on ? Theme.selected : Theme.card; opacity: modelData.used ? 0.55 : 1
                    Behavior on color { CAnim {} }
                    Enter { of: bit; order: bit.index; dy: 30; fade: false }
                    Rectangle {
                        x: 20; anchors.verticalCenter: parent.verticalCenter; width: 22; height: 22; radius: 7
                        color: bit.on ? Theme.accent : "transparent"; border { width: bit.on ? 0 : 2; color: Theme.dim }
                        Icon { anchors.centerIn: parent; text: bit.modelData.used ? "lock" : "check"; size: bit.modelData.used ? 13 : 16; color: bit.modelData.used ? Theme.dim : Theme.accentText; scale: bit.on || bit.modelData.used ? 1 : 0; Behavior on scale { Anim { type: Anim.FastSpatial } } }
                    }
                    Column {
                        x: 60; width: parent.width - 170; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                        Label { width: parent.width; elide: Text.ElideRight; text: `${bit.modelData.name}  \u00b7  ${bit.modelData.what}`; font.pixelSize: Theme.px(14); color: bit.on ? Theme.selectedText : Theme.text }
                        Label { width: parent.width; elide: Text.ElideMiddle; color: bit.on ? Theme.selectedText : Theme.dim; font.pixelSize: Theme.px(12)
                            text: bit.modelData.used ? `In use by ${bit.modelData.used}` : [bit.modelData.short, bit.modelData.time ? win.ago(bit.modelData.time) : "", bit.modelData.back].filter(x => x).join("  \u00b7  ") }
                    }
                    Label { anchors { right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter } text: win.human(bit.modelData.size); bold: true; font.pixelSize: Theme.px(15); color: bit.on ? Theme.selectedText : Theme.accent }
                    StateLayer { enabled: !bit.modelData.used && !sweep.running; onClicked: win.pick([bit.modelData], !bit.on) }
                }
            }
            Item {
                id: foot
                anchors { bottom: parent.bottom; left: parent.left; right: parent.right } height: 50
                Label {
                    anchors { left: parent.left; leftMargin: 6; right: broom.left; rightMargin: 16; verticalCenter: parent.verticalCenter }
                    wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight; font.pixelSize: Theme.px(12); color: win.trouble ? Theme.critical : Theme.dim
                    text: win.trouble || "Deleted for good, not to the Trash. You need the internet to get packages back"
                }
                HoldButton {
                    id: broom
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    enabled: win.chosen.length > 0 && !sweep.running; opacity: enabled ? 1 : 0.5
                    icon: "cleaning_services"
                    word: sweep.running ? "Deleting" : win.chosen.length ? `Hold to delete ${win.human(win.chosen.reduce((n, j) => n + j.size, 0))}` : "Pick something"
                    onHeld: { fill = 0; win.freed = 0; win.trouble = ""; sweep.command = ["python3", "-I", Quickshell.shellPath("scripts/clean.py"), "remove", ...win.chosen.map(j => j.path)]; sweep.running = true; }
                }
            }
            Rara { anchors { centerIn: heap } visible: win.junk.length === 0; size: 100; mood: look.running ? "work" : "sleep" }
        }
    }
}
