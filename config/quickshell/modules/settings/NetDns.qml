import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.components

// Who finds the addresses of websites, for every network of this computer
Group {
    id: root
    property var st: null
    property var ms: ({})
    property var found: null              // what the last test said
    property string going: ""             // being set right now
    property string said: ""
    property bool fine: true
    readonly property string script: Quickshell.shellPath("scripts/dns.py")
    readonly property real best: Math.min(...Object.values(ms).filter(v => v > 0), 9999)
    title: "DNS, finds the addresses of websites"
    function use(...a) { if (going) return; said = ""; going = a[0]; set.command = ["python3", "-I", script, "use", ...a]; set.running = true; }
    function compare() { if (test.running) return; ms = {}; found = null; test.running = true; }
    Process { id: look; running: true; command: ["python3", "-I", root.script, "state"]; stdout: StdioCollector { onStreamFinished: { try { root.st = JSON.parse(text); } catch (e) {} } } }
    Process {
        id: test
        command: ["python3", "-I", root.script, "test"]
        stdout: SplitParser { onRead: l => { let m; try { m = JSON.parse(l); } catch (e) { return; } if (m.done) root.found = m.done; else root.ms = Object.assign({}, root.ms, { [m.id]: m.ms ?? -1 }); } }
    }
    Process {
        id: set
        stdout: StdioCollector { onStreamFinished: { try { const m = JSON.parse(text); root.fine = !m.error; root.said = m.error ?? (m.now === "automatic" ? "Your network chooses again" : m.safe ? "Encrypted, and tried: names are found this way now" : "Names are found this way now"); if (m.ok) root.st = m; } catch (e) { root.fine = false; root.said = "That did not work"; } } }
        onExited: { root.going = ""; look.running = true; }
    }
    SetRow {
        title: "For the whole computer"
        note: !root.st ? "" : !root.st.able ? root.st.why : root.found?.stolen ? "Your provider answers every plain question itself, whichever server you choose. " + (root.found.encrypts ? "The encrypted ones here get through" : "Only encrypted DNS gets through, which needs systemd-resolved") : root.st.safe ? "Encrypted, so nobody on the way reads or changes what you look up" : root.st.encrypts ? "Automatic is not encrypted, the others here are" : "Without systemd-resolved it is not encrypted"
        Btn { visible: root.st?.able ?? false; icon: test.running ? "hourglass_top" : "speed"; word: test.running ? "Asking..." : "Compare"; onClicked: root.compare() }
    }
    Grid {
        id: grid
        visible: root.st?.able ?? false
        x: 18; columns: 3; spacing: 8; bottomPadding: 12
        Repeater {
            model: root.st ? [{ id: "automatic", name: "Automatic", note: "What your network says", icon: "auto_awesome" }, ...root.st.list] : []
            Rectangle {
                id: card
                required property var modelData
                readonly property bool on: root.st.now === modelData.id
                readonly property bool busy: root.going === modelData.id
                readonly property int took: root.ms[modelData.id] ?? 0
                width: (root.width - 36 - 16) / 3; height: 80; radius: 20
                color: on ? Theme.accent : Theme.surface
                Behavior on color { CAnim {} }
                readonly property color fg: on ? Theme.accentText : Theme.text
                Icon { x: 14; y: 9; size: 20; filled: card.on; color: card.on ? card.fg : Theme.accent; text: card.busy ? "hourglass_top" : card.on ? "check_circle" : card.modelData.icon }
                Label { x: 42; y: 13; width: parent.width - 54 - (time.visible ? time.implicitWidth + 6 : 0); elide: Text.ElideRight; bold: true; color: card.fg; text: card.modelData.name }
                Label { id: time; visible: card.took !== 0; anchors { right: parent.right; rightMargin: 14 } y: 14; font.pixelSize: Theme.px(12); bold: card.took === root.best; color: card.took < 0 ? (card.on ? card.fg : Theme.critical) : card.on ? card.fg : card.took === root.best ? Theme.accent : Theme.dim; text: card.took < 0 ? "No answer" : card.took + " ms" }
                Label { x: 14; y: 41; width: parent.width - 28; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; font.pixelSize: Theme.px(12); color: card.fg; opacity: 0.75; text: card.busy ? "Setting it and trying it..." : card.modelData.note }
                StateLayer { tint: card.fg; onClicked: if (!card.on) root.use(card.modelData.id) }
            }
        }
    }
    Row {
        visible: root.st?.able ?? false
        x: 18; spacing: 8; bottomPadding: 12
        Field { id: own; width: root.width - 36 - go.implicitWidth - 8; value: root.st?.now === "own" ? root.st.servers.join(" ") : ""; hint: "Or a server of your own, like 192.168.1.5"; onSent: go.clicked() }
        Btn { id: go; word: root.going && !root.st.list.some(x => x.id === root.going) && root.going !== "automatic" ? "Trying..." : "Use"; onClicked: { const l = own.text.split(/[\s,;]+/).filter(x => x); if (l.length) root.use(...l); } }
    }
    Row {
        visible: root.said !== ""
        x: 18; spacing: 10; bottomPadding: 14
        Icon { size: 18; text: root.fine ? "check_circle" : "error"; color: root.fine ? Theme.accent : Theme.critical }
        Label { width: root.width - 64; wrapMode: Text.Wrap; text: root.said }
    }
}
