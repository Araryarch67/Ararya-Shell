import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.components

// Where packages come from: measures other servers against the one in use, and changes only for a real gain
Group {
    id: root
    property var st: null
    property var servers: []
    property var speed: ({})
    property string at: ""
    property string step: ""
    property var done: null
    property string said: ""
    property bool fine: true
    readonly property string script: Quickshell.shellPath("scripts/mirrors.py")
    readonly property real peak: Math.max(1, ...Object.values(speed))
    readonly property bool busy: find.running || set.running
    title: "Downloads of the system"
    function host(u) { return u.replace(/^https?:\/\//, "").split("/")[0]; }
    function rate(b) { return b <= 0 ? "No answer" : b >= 1e6 ? (b / 1e6).toFixed(1) + " MB/s" : Math.round(b / 1e3) + " KB/s"; }
    function go() { servers = []; speed = {}; done = null; said = ""; at = ""; step = "Looking for servers near you"; find.running = true; }
    function change(...a) { said = ""; set.command = ["python3", "-I", script, ...a]; set.running = true; }
    Process { id: look; running: true; command: ["python3", "-I", root.script, "state"]; stdout: StdioCollector { onStreamFinished: { try { root.st = JSON.parse(text); } catch (e) {} } } }
    Process {
        id: find
        command: ["setpriv", "--pdeathsig", "TERM", "python3", "-I", root.script, "find"]
        stdout: SplitParser {
            onRead: l => {
                let m; try { m = JSON.parse(l); } catch (e) { return; }
                if (m.step) root.step = m.step;
                if (m.servers) { root.servers = m.servers; root.step = "Measuring"; }
                if (m.at) root.at = m.at;
                if (m.url) root.speed = Object.assign({}, root.speed, { [m.url]: m.speed });
                if (m.done) root.done = m.done;
                if (m.error) { root.fine = false; root.said = m.error; }
            }
        }
        onExited: { root.at = ""; root.step = ""; look.running = true; }
    }
    Process {
        id: set
        stdout: StdioCollector { onStreamFinished: { try { const m = JSON.parse(text); root.fine = !m.error; root.said = m.error ?? "Downloads now come from " + root.host(m.now[0]) + ". The ones from before stay behind it in the list"; if (m.ok) { root.st = m; root.done = null; root.servers = []; } } catch (e) { root.fine = false; root.said = "That did not work"; } } }
    }
    SetRow {
        title: !root.st ? "Looking..." : !root.st.able ? "Server" : root.host(root.st.now[0])
        note: !root.st ? "" : !root.st.able ? root.st.note : root.busy && root.step ? root.step + "..." : root.done ? (root.done.faster ? (root.done.before > 0 ? "Yours gives " + root.rate(root.done.before) + ", " : "Yours does not answer, ") + root.done.host + " gives " + root.rate(root.done.speed) : "Yours is as good as it gets, " + root.rate(root.done.speed) + ". Nothing was changed") : root.st.again ? "In use now. " + root.st.again + " also changes this list by itself" : "In use now. Measuring takes half a minute and up to 25 MB"
        Btn { visible: !root.busy && !root.done && (root.st?.back ?? false); icon: "undo"; word: "Previous"; onClicked: root.change("back") }
        Btn { visible: !!root.done?.faster && !root.busy; main: true; icon: "bolt"; word: "Use it"; onClicked: root.change("use", root.done.best) }
        Btn { visible: root.st?.able ?? false; main: !root.done?.faster && !root.busy; icon: root.busy ? "hourglass_top" : "speed"; word: root.busy ? "Measuring..." : root.done ? "Again" : "Find the fastest"; onClicked: if (!root.busy) root.go() }
    }
    Column {
        visible: root.servers.length > 0
        x: 18; width: root.width - 36; spacing: 4; bottomPadding: 14
        Repeater {
            model: root.servers
            Item {
                id: row
                required property var modelData
                required property int index
                readonly property real v: root.speed[modelData.url] ?? -1
                readonly property bool win: root.done !== null && root.done.best === modelData.url
                width: parent.width; height: 30
                Enter { of: row; order: row.index; dy: 10 }
                Label { id: who; width: 230; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; bold: row.win || row.modelData.now; text: row.modelData.host }
                Rectangle {
                    x: 240; width: parent.width - 240 - 92; height: 12; radius: 6; anchors.verticalCenter: parent.verticalCenter; color: Theme.surface
                    Rectangle {
                        height: 12; radius: 6; width: row.v <= 0 ? 0 : Math.max(12, parent.width * row.v / root.peak); color: row.win ? Theme.accent : row.modelData.now ? Theme.variant : Qt.alpha(Theme.accent, 0.45)
                        Behavior on width { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
                    }
                }
                Label { anchors { right: parent.right; verticalCenter: parent.verticalCenter } font.pixelSize: Theme.px(12); bold: row.win; color: row.win ? Theme.accent : row.v === 0 ? Theme.critical : Theme.dim; text: root.at === row.modelData.url ? "..." : row.v < 0 ? "" : root.rate(row.v) }
            }
        }
        Label { topPadding: 4; width: parent.width; elide: Text.ElideRight; font.pixelSize: Theme.px(12); color: Theme.dim; text: "The first one is yours. Another one has to be a tenth faster, twice in a row" }
    }
    Row {
        visible: root.said !== ""
        x: 18; spacing: 10; bottomPadding: 14
        Icon { size: 18; text: root.fine ? "check_circle" : "error"; color: root.fine ? Theme.accent : Theme.critical }
        Label { width: root.width - 64; wrapMode: Text.Wrap; text: root.said }
    }
}
