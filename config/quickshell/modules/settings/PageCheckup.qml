import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.components
import qs.services
import qs.modules.auth

// What usually goes wrong on Hyprland and Arch, and a button that repairs it (scripts/checkup.py)
Column {
    id: root
    spacing: 18
    property var rows: []
    property var old: []                  // shown until the new answers are in
    property string fixing: ""
    property string failed: ""
    readonly property string script: Quickshell.shellPath("scripts/checkup.py")
    readonly property bool busy: look.running
    readonly property var shown: busy && old.length ? old.map(o => rows.find(r => r.id === o.id) ?? o) : rows
    readonly property var bad: shown.filter(r => r.ok === false)
    readonly property var maybe: shown.filter(r => r.ok === null)
    readonly property var good: shown.filter(r => r.ok === true)
    property bool all: false
    function go() { if (look.running) return; old = rows; rows = []; look.running = true; }
    function repair(r) {
        failed = "";
        if (r.install) { Quickshell.execDetached(DefaultApps.terminal(["sh", "-c", 'echo "Installs: $*"; echo; sudo pacman -S --needed "$@"; echo; printf "Press Enter to close "; read -r _', "sh", ...r.install.split(" ")])); later.start(); return; }
        fixing = r.id;
        mend.command = ["python3", "-I", script, "fix", r.id];
        mend.running = true;
    }
    Component.onCompleted: go()
    Timer { id: later; interval: 15000; onTriggered: root.go() }
    Process {
        id: look
        command: ["setpriv", "--pdeathsig", "TERM", "python3", "-I", root.script, "look"]
        stdout: SplitParser { onRead: l => { let m; try { m = JSON.parse(l); } catch (e) { return; } if (!m.done) root.rows = root.rows.concat([m]); } }
    }
    Process {
        id: mend
        onExited: code => { root.failed = code ? root.fixing : ""; root.fixing = ""; root.go(); }
    }

    Rectangle {
        width: root.width; height: 124; radius: 28; color: Theme.selected
        Item {
            id: badge
            x: 24; anchors.verticalCenter: parent.verticalCenter; width: 72; height: 72
            Cookie { anchors.fill: parent; color: root.bad.length ? Theme.critical : Theme.accent; RotationAnimation on rotation { running: root.busy; from: 0; to: 360; duration: 2600; loops: Animation.Infinite } }
            Icon { anchors.centerIn: parent; size: 32; filled: true; color: Theme.accentText; text: root.bad.length ? "build" : "stethoscope" }
        }
        Column {
            anchors { left: badge.right; leftMargin: 20; right: acts.left; rightMargin: 12; verticalCenter: parent.verticalCenter } spacing: 3
            Label { width: parent.width; elide: Text.ElideRight; bold: true; font.pixelSize: Theme.px(19); color: Theme.selectedText; text: root.busy && !root.old.length ? "Looking..." : !root.bad.length ? "Everything looks fine" : root.bad.length === 1 ? "One thing needs you" : `${root.bad.length} things need you` }
            Label { width: parent.width; wrapMode: Text.Wrap; color: Theme.selectedText; opacity: 0.85; text: "Looks for what people run into most: screen sharing, sleep, sound, NVIDIA, passwords and more. Nothing changes until you press a button." }
        }
        Row { id: acts; anchors { right: parent.right; rightMargin: 22; verticalCenter: parent.verticalCenter } spacing: 8; Btn { icon: "auto_awesome"; word: "Ask Gemini"; onClicked: Shell.help("Look over my setup: run the check-up, read the logs and tell me what really needs attention, most important first.") } Btn { main: true; icon: "refresh"; word: "Again"; onClicked: root.go() } }
    }
    component Line: Item {
        id: row
        property var r
        width: root.width; height: Math.max(60, words.implicitHeight + 24)
        Icon { x: 18; anchors.verticalCenter: parent.verticalCenter; size: 22; filled: true; text: row.r?.ok === true ? "check_circle" : row.r?.ok === false ? "error" : "info"; color: row.r?.ok === false ? Theme.critical : row.r?.ok === true ? Theme.accent : Theme.variant }
        Column {
            id: words
            anchors { left: parent.left; leftMargin: 54; right: why.visible ? why.left : act.visible ? act.left : parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } spacing: 2
            Label { width: parent.width; elide: Text.ElideRight; text: row.r?.name ?? "" }
            Label { width: parent.width; wrapMode: Text.Wrap; color: root.failed === row.r?.id ? Theme.critical : Theme.dim; font.pixelSize: Theme.px(12); text: root.failed === row.r?.id ? "That did not work. Nothing else was changed" : row.r?.note ?? "" }
        }
        IconButton { id: why; visible: row.r?.ok === false || row.r?.ok === null; anchors { right: act.visible ? act.left : parent.right; rightMargin: act.visible ? 6 : 14; verticalCenter: parent.verticalCenter } implicitWidth: 34; implicitHeight: 34; icon: "auto_awesome"; tone: Theme.accent; onClicked: Shell.help(`The check-up says "${row.r.name}: ${row.r.note}". What does that mean here, and how do I solve it?`) }
        Btn { id: act; anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } visible: !!row.r?.fix; main: row.r?.ok === false; icon: root.fixing === row.r?.id ? "hourglass_top" : row.r?.install ? "download" : "build"; word: root.fixing === row.r?.id ? "Working" : row.r?.fix ?? ""; onClicked: if (!root.fixing) root.repair(row.r) }
    }
    Group { visible: root.bad.length > 0; title: "Needs you"; Repeater { model: root.bad.length; Line { required property int index; r: root.bad[index] } } }
    Group { visible: root.maybe.length > 0; title: "Good to know"; Repeater { model: root.maybe.length; Line { required property int index; r: root.maybe[index] } } }
    Group {
        visible: root.good.length > 0
        title: "Fine"
        SetRow { title: `${root.good.length} checks passed`; Btn { icon: root.all ? "expand_less" : "expand_more"; word: root.all ? "Hide" : "Show"; onClicked: root.all = !root.all } }
        Repeater { model: root.all ? root.good.length : 0; Line { required property int index; r: root.good[index] } }
    }
}
