import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services
import qs.components

// What games need, whether it works, and one button that sets up whatever is missing
Column {
    id: root
    spacing: 18
    property var groups: []
    property bool inside: false        // shown by Ararya Game
    property int missing: 0
    property var checks: []
    readonly property int off: checks.filter(c => !c.ok).length
    readonly property int todo: missing + checks.filter(c => !c.ok && c.easy).length
    onMissingChanged: if (loaded) test.running = true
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
    // asks the graphics cards themselves, which wakes them, so not every few seconds
    Process {
        id: test
        running: true
        command: [root.script, "check"]
        stdout: StdioCollector { onStreamFinished: root.checks = text.trim().split("\n").filter(l => l.includes("|")).map(l => { const [ok, title, note, easy] = l.split("|"); return { ok: ok === "1", title, note, easy: easy === "1" }; }) }
    }
    // packages also come from elsewhere, so keep looking while this page is open
    Timer { running: true; interval: 4000; repeat: true; onTriggered: look.running = true }

    Group {
        SetRow {
            title: !root.loaded || !root.checks.length ? "Checking" : root.todo ? "Not ready yet" : root.off ? "Almost ready" : "Ready for games"
            note: root.todo ? `${root.missing ? root.missing + " packages are missing. " : ""}One button does the rest. You see every step first` : root.off ? "Look at the line below that is not right" : "Vulkan answers, and everything below is installed"
            Rectangle {
                visible: root.loaded && root.todo > 0
                width: word.implicitWidth + 36; height: 38; radius: 19
                color: Theme.accent
                Label { id: word; anchors.centerIn: parent; text: "Set it all up"; bold: true; color: Theme.accentText }
                StateLayer { tint: Theme.accentText; onClicked: Jobs.run("Everything for games", [root.script, "install"], { only: ["pacman", "cp", "sed", "tee", "usermod", "sysctl", "modprobe"] }) }
            }
            Icon { visible: root.loaded && root.checks.length > 0 && root.off === 0 && root.missing === 0; text: "check_circle"; size: 24; color: Theme.accent; anchors.verticalCenter: parent.verticalCenter }
        }
    }
    Group {
        visible: !root.inside
        SetRow {
            title: "Ararya Game"; note: "Proton, GameMode and MangoHud for each game"
            Btn { anchors.verticalCenter: parent.verticalCenter; icon: "trophy"; word: "Open"; onClicked: { Shell.settings = false; Shell.game = true; } }
        }
    }
    Group {
        visible: root.checks.length > 0
        title: "Does it work?"
        Repeater {
            model: root.checks
            SetRow { id: fact; required property var modelData; title: modelData.title; note: modelData.note; Icon { text: fact.modelData.ok ? "check_circle" : "error"; size: 20; color: fact.modelData.ok ? Theme.dim : Theme.critical; anchors.verticalCenter: parent.verticalCenter } }
        }
        SetRow {
            title: "See for yourself"; note: "A turning cube, drawn with Vulkan"
            Btn { anchors.verticalCenter: parent.verticalCenter; icon: "refresh"; word: test.running ? "Checking" : "Check again"; onClicked: { look.running = true; test.running = true; } }
            Btn { anchors.verticalCenter: parent.verticalCenter; icon: "deployed_code"; word: "Show it"; onClicked: Quickshell.execDetached(["vkcube"]) }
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
        visible: !root.inside
        title: "Steam launch options"
        SetRow {
            title: root.launch
            note: "Paste into a game's Properties to use the NVIDIA card, GameMode, and the FPS overlay."
            IconButton { id: copy; property bool done: false; icon: done ? "check" : "content_copy"; tone: Theme.variant; onClicked: { Quickshell.clipboardText = root.launch; done = true; back.restart(); }
                Timer { id: back; interval: 1500; onTriggered: copy.done = false } }
        }
    }
}
