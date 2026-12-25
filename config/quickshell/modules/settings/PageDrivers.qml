import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.components
import qs.modules.auth

// Every driver, graphics first, and a test that really tries them
Column {
    id: root
    spacing: 18
    property var d: null
    property var tests: []
    property var sum: null
    readonly property string script: Quickshell.shellPath("scripts/drivers.py")
    readonly property bool busy: test.running
    readonly property int missing: d ? [...d.cards.map(c => c.packages), d.common].reduce((n, l) => n + l.filter(p => !p.version).length, 0) : 0
    readonly property var groups: { const m = []; for (const t of tests) { let g = m.find(x => x.name === t.group); if (!g) m.push(g = { name: t.group, rows: [] }); g.rows.push(t); } return m; }
    readonly property bool restart: tests.some(t => t.ok === false && t.fix === "restart")
    Process { id: look; running: true; command: ["python3", "-I", root.script, "list"]; stdout: StdioCollector { onStreamFinished: { try { const n = JSON.parse(text); if (JSON.stringify(n) !== JSON.stringify(root.d)) root.d = n; } catch (e) {} } } }
    Timer { running: true; interval: 6000; repeat: true; onTriggered: look.running = true }
    Process {
        id: test
        command: ["setpriv", "--pdeathsig", "TERM", "python3", "-I", root.script, "test"]
        stdout: SplitParser { onRead: l => { let m; try { m = JSON.parse(l); } catch (e) { return; } if (m.done) root.sum = m; else root.tests = root.tests.concat([m]); } }
    }
    function go() { tests = []; sum = null; test.running = true; }
    function fix() { Quickshell.execDetached(["kitty", "--title", "Ararya Drivers", "python3", "-I", script, "fix"]); }

    Rectangle {
        width: root.width; height: 124; radius: 28; color: Theme.selected
        Item {
            id: badge
            x: 24; anchors.verticalCenter: parent.verticalCenter; width: 72; height: 72
            Cookie { anchors.fill: parent; color: root.sum && root.sum.bad > 0 ? Theme.critical : Theme.accent; RotationAnimation on rotation { running: root.busy; from: 0; to: 360; duration: 2600; loops: Animation.Infinite } }
            Icon { anchors.centerIn: parent; size: 32; filled: true; color: Theme.accentText; text: root.busy ? "hourglass_top" : !root.sum ? "memory" : root.sum.bad ? "build" : "sports_esports" }
        }
        Column {
            anchors { left: badge.right; leftMargin: 20; right: acts.left; rightMargin: 12; verticalCenter: parent.verticalCenter } spacing: 3
            Label { width: parent.width; elide: Text.ElideRight; bold: true; font.pixelSize: Theme.px(19); color: Theme.selectedText; text: root.busy ? "Testing..." : !root.sum ? "Are the drivers fine?" : root.sum.bad ? `${root.sum.bad} thing${root.sum.bad > 1 ? "s" : ""} to fix` : "Ready for games" }
            Label { width: parent.width; wrapMode: Text.Wrap; color: Theme.selectedText; opacity: 0.85; text: root.busy ? (root.tests[root.tests.length - 1]?.name ?? "") : !root.sum ? "Draws with every graphics card, checks Vulkan, OpenGL, video and 32-bit games" : root.restart ? "Restart the computer, then test again" : `${root.sum.good} checks passed` }
        }
        Row {
            id: acts
            anchors { right: parent.right; rightMargin: 22; verticalCenter: parent.verticalCenter } spacing: 8
            Btn { visible: !root.busy && (root.missing > 0 || root.tests.some(t => t.ok === false && ["packages", "multilib", "maps"].includes(t.fix))); danger: true; icon: "build"; word: "Fix"; onClicked: root.fix() }
            Btn { visible: !root.busy; main: true; icon: "play_arrow"; word: root.sum ? "Again" : "Test"; onClicked: root.go() }
        }
    }
    Repeater {
        model: root.groups.length
        Group {
            id: g
            required property int index
            readonly property var m: root.groups[index]
            title: m?.name ?? ""
            Repeater {
                model: g.m?.rows.length ?? 0
                Item {
                    id: row
                    required property int index
                    readonly property var t: g.m?.rows[index]
                    Enter { of: row; order: 0; dy: 14 }
                    width: root.width; height: 40
                    Icon { x: 18; anchors.verticalCenter: parent.verticalCenter; size: 20; filled: true; text: row.t?.ok === true ? "check_circle" : row.t?.ok === false ? "error" : "info"; color: row.t?.ok === true ? Theme.accent : row.t?.ok === false ? Theme.critical : Theme.dim }
                    Label { x: 50; width: 220; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: row.t?.name ?? "" }
                    Label { x: 276; width: parent.width - 294; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: row.t?.note ?? ""; color: Theme.dim; font.pixelSize: Theme.px(12) }
                }
            }
        }
    }

    CardChoice {}

    component Pack: Item {
        id: pack
        property var p
        width: root.width; height: 38
        Icon { x: 18; anchors.verticalCenter: parent.verticalCenter; size: 18; text: pack.p.version ? "check_circle" : "download"; color: pack.p.version ? Theme.dim : Theme.critical }
        Label { x: 48; width: 200; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: pack.p.name }
        Label { x: 252; width: parent.width - 420; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: pack.p.note; color: Theme.dim; font.pixelSize: Theme.px(12) }
        Label { anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter } text: pack.p.version || "Missing"; color: pack.p.version ? Theme.variant : Theme.critical; font.pixelSize: Theme.px(12) }
    }
    Repeater {
        model: root.d?.cards ?? []
        Group {
            id: card
            required property var modelData
            title: modelData.name
            SetRow { title: modelData.driver || "No driver"; note: [({ nvidia: "NVIDIA", intel: "Intel", amd: "AMD" })[card.modelData.maker] ?? "", card.modelData.main ? "draws the desktop" : "for games and heavy work", card.modelData.pci].filter(x => x).join(", "); Label { anchors.verticalCenter: parent.verticalCenter; text: card.modelData.version; color: Theme.variant } }
            Repeater { model: card.modelData.packages; Pack { required property var modelData; p: modelData } }
        }
    }
    Group { visible: !!root.d; title: "For every card"; Repeater { model: root.d?.common ?? []; Pack { required property var modelData; p: modelData } } }
    Group {
        visible: !!root.d
        title: "Other devices"
        Repeater { model: root.d?.others ?? []; SetRow { id: o; required property var modelData; title: modelData.kind; note: [modelData.maker, modelData.name].filter(x => x).join(" "); Label { anchors.verticalCenter: parent.verticalCenter; text: o.modelData.driver || "No driver"; color: o.modelData.driver ? Theme.variant : Theme.critical } Icon { anchors.verticalCenter: parent.verticalCenter; text: o.modelData.icon; size: 20; color: Theme.variant } } }
    }
    Group {
        title: "Firmware"
        SetRow { title: "Updates for the BIOS and devices"; note: "Asks the maker's list (fwupd) in a terminal. Nothing is installed without your yes"; Btn { icon: "system_update_alt"; word: "Look"; onClicked: Quickshell.execDetached(["kitty", "--title", "Ararya Drivers", "sh", "-c", "command -v fwupdmgr >/dev/null || sudo pacman -S --needed fwupd; fwupdmgr refresh; fwupdmgr update; echo; read -rp 'Press Enter to close'"]) } }
    }
}
