import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.components
import qs.services

// Printers, and what waits to be printed (scripts/printers.py)
Column {
    id: root
    spacing: 18
    property var d: ({ ready: true, finds: true, missing: [], names: true, printers: [], jobs: [] })
    property bool known: false
    property var found: null
    property string open: ""
    property string sure: ""
    property string busy: ""
    property string error: ""
    property bool byHand: false
    readonly property string script: Quickshell.shellPath("scripts/printers.py")
    readonly property bool lacks: known && (!d.ready || !d.finds || d.missing.length > 0 || !d.names)
    Component.onCompleted: ask.running = true
    function act(...a) { if (work.running) return; error = ""; busy = a[0] + ":" + (a[a.length - 1] ?? ""); work.command = ["python3", "-I", script, ...a]; work.running = true; }
    function search() { found = null; look.running = true; }
    Process { id: ask; command: ["python3", "-I", root.script, "list"]; stdout: StdioCollector { onStreamFinished: { try { const d = JSON.parse(text), first = !root.known; root.d = d; root.known = true; if (first && d.ready && !d.printers.length) root.search(); } catch (e) {} } } }
    Process { id: look; command: ["python3", "-I", root.script, "find"]; stdout: StdioCollector { onStreamFinished: { try { root.found = JSON.parse(text); } catch (e) { root.found = []; } } } }
    Process { id: work; stdout: StdioCollector { onStreamFinished: { let r = {}; try { r = JSON.parse(text); } catch (e) { r = { error: "That did not work" }; } root.error = r.error ?? ""; if (r.done && root.busy.startsWith("add:")) { root.found = null; root.byHand = false; root.open = r.done; } root.busy = ""; ask.running = true; } } }
    Timer { running: root.d.ready; interval: 4000; repeat: true; onTriggered: ask.running = true }
    Connections { target: Jobs; function onEnded(j) { if (j.tag === "printing") { ask.running = true; root.search(); } } }

    Group {
        visible: root.lacks
        title: "Get ready"
        SetRow {
            title: Jobs.has("printing") ? "Setting up..." : root.d.ready ? "Find printers by themselves" : "Printing is off"
            note: "Installs " + (root.d.missing.length ? root.d.missing.join(", ") + " and turns on" : "nothing, but turns on") + " the print service and the search for printers. Your password is asked once."
            Btn { main: true; visible: !Jobs.has("printing"); icon: "print"; word: "Set up"; onClicked: Jobs.run("Set up printing", ["python3", "-I", root.script, "setup"], { only: ["pacman", "systemctl", "sed"], tag: "printing" }) }
        }
    }
    JobStrip { width: root.width; visible: Jobs.now?.tag === "printing" && there }
    Group {
        visible: root.d.ready
        title: "Your printers"
        Label { visible: root.d.printers.length === 0; leftPadding: 18; height: 44; verticalAlignment: Text.AlignVCenter; text: root.known ? "None yet" : "Looking..."; color: Theme.dim }
        Repeater {
            model: root.d.printers
            Column {
                id: one
                required property var modelData
                readonly property bool wide: root.open === modelData.name
                readonly property var waits: root.d.jobs.filter(j => j.printer === modelData.name)
                width: root.width
                Item {
                    width: parent.width; height: 58
                    Icon { x: 20; anchors.verticalCenter: parent.verticalCenter; text: "print"; size: 21; color: one.modelData.default ? Theme.accent : Theme.variant }
                    Column {
                        x: 56; width: parent.width - 110; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                        Label { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: one.modelData.title; font.pixelSize: Theme.px(14) }
                        Label {
                            width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; font.pixelSize: Theme.px(12); color: one.modelData.state === "paused" ? Theme.critical : Theme.dim
                            text: [one.modelData.state === "paused" ? "Stopped" : one.modelData.state === "printing" ? "Printing" : "Ready", one.modelData.note, one.waits.length ? one.waits.length + " waiting" : "", one.modelData.default ? "Used first" : ""].filter(x => x).join(" · ")
                        }
                    }
                    Icon { anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter } text: "expand_more"; size: 19; color: Theme.dim; rotation: one.wide ? 180 : 0; Behavior on rotation { Anim { type: Anim.FastSpatial } } }
                    StateLayer { onClicked: { root.sure = ""; root.open = one.wide ? "" : one.modelData.name; } }
                }
                Column {
                    visible: one.wide; width: parent.width; spacing: 6; bottomPadding: 10
                    Repeater {
                        model: one.wide ? one.waits : []
                        SetRow { required property var modelData; title: "Job " + modelData.id.split("-").pop(); note: Math.max(1, Math.round(modelData.size / 1024)) + " KB, " + modelData.time; Btn { icon: "close"; word: "Cancel"; onClicked: root.act("cancel", modelData.id) } }
                    }
                    Flow {
                        x: 18; width: parent.width - 36; spacing: 8
                        Btn { visible: one.modelData.state === "paused"; main: true; icon: "play_arrow"; word: "Start again"; onClicked: root.act("resume", one.modelData.name) }
                        Btn { icon: "description"; word: root.busy === "test:" + one.modelData.name ? "Sending..." : "Test page"; onClicked: root.act("test", one.modelData.name) }
                        Btn { visible: !one.modelData.default; icon: "star"; word: "Use this first"; onClicked: root.act("default", one.modelData.name) }
                        Btn { danger: root.sure === one.modelData.name; icon: "delete"; word: danger ? "Remove it?" : "Remove"; onClicked: { if (danger) root.act("remove", one.modelData.name); else root.sure = one.modelData.name; } }
                    }
                }
            }
        }
    }
    Label { visible: root.error !== ""; leftPadding: 18; width: root.width - 18; wrapMode: Text.Wrap; textFormat: Text.PlainText; color: Theme.critical; text: root.error }
    Group {
        visible: root.d.ready
        title: "Add a printer"
        SetRow {
            title: look.running ? "Searching..." : root.found === null ? "On the network or a cable" : root.found.length ? "Found" : "Nothing found"; note: root.found?.length === 0 ? "Is it on, and in the same Wi-Fi? You can also type its address." : "Most printers of the last fifteen years need no driver"
            Btn { visible: !look.running; main: root.d.printers.length === 0; icon: "search"; word: "Search"; onClicked: root.search() }
            Btn { icon: root.byHand ? "close" : "edit"; word: root.byHand ? "Close" : "Address"; onClicked: root.byHand = !root.byHand }
        }
        Repeater {
            model: root.found ?? []
            SetRow { required property var modelData; title: modelData.name; note: modelData.where; Btn { main: true; icon: root.busy === "add:" + modelData.address ? "hourglass_top" : "add"; word: root.busy === "add:" + modelData.address ? "Adding..." : "Add"; onClicked: root.act("add", modelData.name, modelData.address) } }
        }
        Column {
            visible: root.byHand; x: 18; width: root.width - 36; spacing: 8; bottomPadding: 12
            Field { id: called; width: parent.width; hint: "Name, like Office"; onVisibleChanged: if (visible) take(); onSent: where.take() }
            Field { id: where; width: parent.width; hint: "Address, like 192.168.1.20"; onSent: put.clicked() }
            Btn { id: put; main: true; icon: "add"; word: root.busy.startsWith("add:") ? "Adding..." : "Add"; onClicked: if (where.text.trim()) root.act("add", called.text.trim() || "Printer", where.text.trim()) }
        }
    }
    Group { visible: root.d.ready; title: "More"; SetRow { title: "The page of CUPS"; note: "Paper, ink and drivers, in your browser"; Btn { icon: "open_in_new"; word: "Open"; onClicked: Qt.openUrlExternally("http://localhost:631/printers") } } }
}
