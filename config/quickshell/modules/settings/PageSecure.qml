import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.components
import qs.services
import qs.modules.auth
import qs.modules.disks

// Secure Boot with keys of your own (scripts/secureboot.py), one button at a time
Column {
    id: root
    spacing: 18
    property var d: ({ step: "", files: [], quirks: [] })
    property string busy: ""
    property string error: ""
    property bool all: false
    readonly property string script: Quickshell.shellPath("scripts/secureboot.py")
    readonly property var order: ["install", "sign", "clear", "enroll", "switch", "on"]
    readonly property int at: order.indexOf(d.step)
    readonly property var loose: d.files.filter(f => !f.ok)
    function run(what) { if (work.running) return; error = ""; busy = what; work.command = ["python3", "-I", script, what]; work.running = true; }
    function firmware() { Quickshell.execDetached(["systemctl", "reboot", "--firmware-setup"]); }
    Component.onCompleted: look.running = true
    Connections { target: Jobs; function onEnded(j) { if (j.tag === "secureboot") look.running = true; } }
    Process {
        id: look
        command: ["python3", "-I", root.script, "look"]
        stdout: StdioCollector { onStreamFinished: { try { root.d = JSON.parse(text); } catch (e) { root.error = "Could not see how the computer starts"; } } }
    }
    Process {
        id: work
        stderr: StdioCollector { id: said }
        onExited: code => { root.busy = ""; if (code !== 0 && code !== 126) root.error = said.text.trim().split("\n").pop() || "That did not work"; look.running = true; }
    }

    Rectangle {
        width: root.width; height: Math.max(124, words.implicitHeight + 40); radius: 28; color: Theme.selected
        Item {
            id: badge
            x: 24; anchors.verticalCenter: parent.verticalCenter; width: 72; height: 72
            Cookie { anchors.fill: parent; color: Theme.accent; RotationAnimation on rotation { running: root.busy !== ""; from: 0; to: 360; duration: 2600; loops: Animation.Infinite } }
            Icon { anchors.centerIn: parent; size: 32; filled: true; color: Theme.accentText; text: root.d.on ? "verified_user" : "shield" }
        }
        Column {
            id: words
            anchors { left: badge.right; leftMargin: 20; right: parent.right; rightMargin: 24; verticalCenter: parent.verticalCenter } spacing: 3
            Label { width: parent.width; elide: Text.ElideRight; bold: true; font.pixelSize: Theme.px(19); color: Theme.selectedText; text: root.d.step === "" ? "Looking..." : root.d.on ? "Secure Boot is on" : root.d.step === "none" ? "Not on this computer" : "Secure Boot is off" }
            Label {
                width: parent.width; wrapMode: Text.Wrap; color: Theme.selectedText; opacity: 0.85
                text: root.d.step === "none" ? "It was not started with UEFI, and Secure Boot needs that." : root.d.step === "other" ? `The steps here are made for Arch, where kernels come without a signature. ${Updates.distro} looks after that in its own way: search its help for Secure Boot.` : root.d.on ? (root.d.ours ? "Only what is signed with your keys, those of Microsoft or of the maker can start this computer." : "It uses keys that were not set up here.") : "With it, only what is signed can start this computer. Some games and Windows ask for it. It takes two visits to the firmware (BIOS), and this page says what to do there."
            }
        }
    }
    Label { visible: text !== ""; leftPadding: 18; width: root.width; wrapMode: Text.WordWrap; text: root.error; color: Theme.critical }

    component Step: Item {
        id: step
        property string key
        property int number
        property string title
        property string note
        default property alias control: slot.data
        readonly property int place: root.order.indexOf(key)
        // the firmware can be in setup mode before anything was signed here
        readonly property bool done: root.at > place || key === "clear" && root.d.setup === true
        readonly property bool now: root.at === place
        width: root.width; height: Math.max(62, text.implicitHeight + 26)
        opacity: done || now ? 1 : 0.5
        Rectangle {
            x: 18; anchors.verticalCenter: parent.verticalCenter; width: 30; height: 30; radius: step.now ? 10 : 15
            color: step.done || step.now ? Theme.accent : Theme.surface
            Icon { visible: step.done; anchors.centerIn: parent; text: "check"; size: 18; color: Theme.accentText }
            Label { visible: !step.done; anchors.centerIn: parent; text: step.number; bold: true; color: step.now ? Theme.accentText : Theme.dim }
        }
        Column {
            id: text
            anchors { left: parent.left; leftMargin: 64; right: slot.left; rightMargin: 16; verticalCenter: parent.verticalCenter } spacing: 2
            Label { width: parent.width; elide: Text.ElideRight; text: step.title; bold: step.now; font.pixelSize: Theme.px(14) }
            Label { visible: step.now && text !== ""; width: parent.width; wrapMode: Text.Wrap; text: step.note; color: Theme.dim; font.pixelSize: Theme.px(12) }
        }
        Row { id: slot; visible: step.now; anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter } spacing: 10 }
    }

    Group {
        visible: root.d.windows === true && !root.d.on || root.d.quirks.length > 0
        title: "Good to know"
        SetRow { visible: root.d.windows === true && !root.d.on; title: "Windows is on this computer"; note: "If its disk is locked with BitLocker, Windows asks for the recovery key after step 3. Have it at hand first: account.microsoft.com/devices/recoverykey" }
        Repeater { model: root.d.quirks; SetRow { required property var modelData; title: "The firmware is known for a mistake"; note: modelData.name; Btn { visible: parent.parent.modelData.link.startsWith("https://"); icon: "open_in_new"; word: "Read"; onClicked: Qt.openUrlExternally(parent.parent.modelData.link) } } }
    }

    Group {
        visible: root.at >= 0 && !root.d.on
        title: "Step by step"
        Step { key: "install"; number: 1; title: "Get the tool"; note: "sbctl, from the packages of Arch. About 3 MB"
            Btn { main: true; icon: "download"; word: Jobs.has("secureboot") ? "Working" : "Install"; onClicked: if (!Jobs.has("secureboot")) Jobs.install("Secure Boot tool", ["sbctl"], "secureboot") } }
        Step { key: "sign"; number: 2; title: "Make your keys and sign"; note: "The boot menu and every kernel get your signature. The computer starts as before, and what comes with updates is signed by itself"
            Btn { main: true; icon: "key"; word: root.busy === "sign" ? "Signing" : "Sign"; onClicked: root.run("sign") } }
        Step { key: "clear"; number: 3; title: "Let the firmware forget its old keys"; note: "The computer restarts into the firmware. Look for Security > Secure Boot and choose \"Reset to Setup Mode\", \"Clear Secure Boot keys\" or \"Delete all keys\". Leave Secure Boot off, save, start as usual and open this page again. Nothing else there needs a change"
            HoldButton { implicitHeight: 38; icon: "restart_alt"; word: "Hold to restart"; onHeld: { fill = 0; root.firmware(); } } }
        Step { key: "enroll"; number: 4; title: "Give it your keys"; note: "Those of Microsoft and of the maker go in with them, so the graphics card" + (root.d.windows ? " and Windows" : "") + " keep starting. Everything is checked once more before"
            Btn { main: true; icon: "key"; word: root.busy === "enroll" ? "Working" : "Hand over"; onClicked: root.run("enroll") } }
        Step { key: "switch"; number: 5; title: "Turn Secure Boot on"; note: "In the firmware again: Security > Secure Boot, set it to Enabled and save. If the computer does not start then, set it back to Disabled, and all is as before"
            HoldButton { implicitHeight: 38; icon: "restart_alt"; word: "Hold to restart"; onHeld: { fill = 0; root.firmware(); } } }
    }

    Group {
        visible: root.d.files.length > 0
        title: "What starts this computer"
        SetRow {
            title: root.loose.length ? `${root.loose.length} of ${root.d.files.length} not signed` : `All ${root.d.files.length} signed`
            note: "Looked at " + new Date(root.d.time * 1000).toLocaleString(Qt.locale("en_US"), "ddd d MMM, HH:mm") + (root.loose.length && root.d.on ? ". Sign them before you restart" : "")
            Btn { visible: root.loose.length > 0 || root.d.on === true; main: root.loose.length > 0; icon: "key"; word: root.busy === "sign" ? "Signing" : "Sign again"; onClicked: root.run("sign") }
            Btn { icon: "refresh"; word: root.busy === "check" ? "Looking" : "Check"; onClicked: root.run("check") }
            IconButton { anchors.verticalCenter: parent.verticalCenter; icon: root.all ? "expand_less" : "expand_more"; onClicked: root.all = !root.all }
        }
        Repeater {
            model: root.all ? root.d.files : root.loose
            Item {
                id: file
                required property var modelData
                width: root.width; height: 34
                Icon { x: 20; anchors.verticalCenter: parent.verticalCenter; size: 18; filled: true; text: file.modelData.ok ? "check_circle" : "error"; color: file.modelData.ok ? Theme.accent : Theme.critical }
                Label { x: 50; width: parent.width - 68; elide: Text.ElideMiddle; textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter; text: file.modelData.name; font.pixelSize: Theme.px(12) }
            }
        }
    }
    Label { visible: root.at >= 0; leftPadding: 18; width: root.width - 18; wrapMode: Text.WordWrap; color: Theme.dim; font.pixelSize: Theme.px(12); text: "Turning Secure Boot off in the firmware always brings the old way of starting back. \"Restore factory keys\" there puts the first keys back." }
}
