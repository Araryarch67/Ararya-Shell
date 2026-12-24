import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.components
import qs.services
import qs.modules.apps
import qs.modules.settings

// Ararya Dev: servers that are running, and recent projects
AppWindow {
    id: win
    title: "Ararya Dev"
    onQuit: Shell.dev = false
    property var servers: []
    property var projects: []
    property bool all: false
    property bool ready: false
    readonly property var mine: servers.filter(s => s.project !== "")
    pages: [{ name: "Servers", icon: "dns", badge: mine.length, body: ports }, { name: "Projects", icon: "folder_code", body: work }]
    mood: mine.length ? "work" : "idle"
    says: page === 1 ? "Pick a project and I turn on the light at the workbench." : mine.length ? `${mine.length === 1 ? "One server is" : mine.length + " servers are"} humming on the workbench.` : "The workbench is clear. Start a dev server and it shows up here."
    function ago(t) { const s = Date.now() / 1000 - t; return s < 3600 ? Math.max(1, Math.floor(s / 60)) + " min ago" : s < 86400 ? Math.floor(s / 3600) + " h ago" : Math.floor(s / 86400) + " d ago"; }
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
    Component {
        id: work
        Item {
            Field { id: find; width: parent.width; implicitHeight: 40; radius: 20; hint: "Search projects" }
            ListView {
                id: shelf
                anchors { top: find.bottom; topMargin: 12; bottom: parent.bottom; left: parent.left; right: parent.right }
                clip: true; spacing: 8; boundsBehavior: Flickable.StopAtBounds
                model: win.projects.filter(p => (p.name + p.kind).toLowerCase().includes(find.text.trim().toLowerCase()))
                delegate: Rectangle {
                    id: job
                    required property var modelData
                    required property int index
                    width: shelf.width; height: 74; radius: 22; color: Theme.card
                    Enter { of: job; order: job.index; dy: 30 }
                    Rectangle { x: 16; anchors.verticalCenter: parent.verticalCenter; width: 42; height: 42; radius: 14; color: Theme.selected; Icon { anchors.centerIn: parent; text: "folder_code"; size: 20; color: Theme.selectedText } }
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
                        Btn { implicitHeight: 38; radius: 19; main: true; icon: "edit"; word: "Edit"; onClicked: { win.term(job.modelData.dir, ["sh", "-c", 'command -v nvim >/dev/null && exec nvim . || exec "${EDITOR:-vim}" .']); win.quit(); } }
                    }
                }
            }
        }
    }
}
