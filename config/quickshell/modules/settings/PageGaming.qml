import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services
import qs.components

// Packages games need, with one button that installs whatever is missing
Column {
    id: root
    spacing: 18
    property var groups: []
    property int missing: 0
    property bool loaded: false
    readonly property string script: Quickshell.shellPath("scripts/gaming.sh")
    readonly property string launch: "prime-run gamemoderun mangohud %command%"

    Process {
        id: look
        running: true
        command: [root.script, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const map = new Map();
                let n = 0;
                for (const line of text.trim().split("\n")) {
                    const [group, name, have, note] = line.split("|");
                    if (!name) continue;
                    if (!map.has(group)) map.set(group, []);
                    map.get(group).push({ name, note, have: have === "1" });
                    if (have !== "1") n++;
                }
                const next = [...map].map(([name, rows]) => ({ name, rows }));
                if (JSON.stringify(next) !== JSON.stringify(root.groups)) root.groups = next;
                root.missing = n;
                root.loaded = true;
            }
        }
    }
    // the install runs in a terminal, so keep looking while this page is open
    Timer { running: true; interval: 4000; repeat: true; onTriggered: look.running = true }

    Group {
        SetRow {
            title: !root.loaded ? "Checking packages" : root.missing === 0 ? "Ready for games" : `${root.missing} packages missing`
            note: root.missing === 0 ? "Everything below is installed." : "Opens a terminal, shows what will be installed, and asks for your password."
            Rectangle {
                visible: root.missing > 0
                width: word.implicitWidth + 36; height: 38; radius: 19
                color: Theme.accent
                Label { id: word; anchors.centerIn: parent; text: "Install all"; bold: true; color: Theme.accentText }
                StateLayer { tint: Theme.accentText; onClicked: Quickshell.execDetached(DefaultApps.terminal([root.script, "install"])) }
            }
            Icon { visible: root.loaded && root.missing === 0; text: "check_circle"; size: 24; color: Theme.accent; anchors.verticalCenter: parent.verticalCenter }
        }
    }
    Repeater {
        model: root.groups
        Group {
            id: group
            required property var modelData
            title: modelData.name
            Repeater {
                model: group.modelData.rows
                SetRow {
                    id: row
                    required property var modelData
                    title: modelData.name
                    note: modelData.note
                    Label { text: row.modelData.have ? "Installed" : "Missing"; color: row.modelData.have ? Theme.dim : Theme.accent; anchors.verticalCenter: parent.verticalCenter }
                    Icon { text: row.modelData.have ? "check_circle" : "download"; size: 20; color: row.modelData.have ? Theme.dim : Theme.accent; anchors.verticalCenter: parent.verticalCenter }
                }
            }
        }
    }
    Group {
        title: "Steam launch options"
        SetRow {
            title: root.launch
            note: "Paste into a game's Properties to use the NVIDIA card, GameMode, and the FPS overlay."
            IconButton { id: copy; property bool done: false; icon: done ? "check" : "content_copy"; tone: Theme.variant; onClicked: { Quickshell.clipboardText = root.launch; done = true; back.restart(); }
                Timer { id: back; interval: 1500; onTriggered: copy.done = false } }
        }
    }
}
