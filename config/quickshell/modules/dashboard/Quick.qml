import QtQuick
import qs.config
import qs.components
import qs.services

// Tools within reach, below the dashboard cards
Row {
    id: root
    spacing: 10
    readonly property var tools: [
        { icon: "bedtime", name: "Night light", on: Night.on, run: () => Night.toggle() },
        { icon: "radio_button_checked", name: Recorder.on ? Recorder.clock : "Record", on: Recorder.on, run: () => { if (Recorder.on) Recorder.stop(); else go(() => Shell.shot("record")); } },
        { icon: "content_paste", name: "Clipboard", run: () => Shell.show("clipboard") },
        { icon: "timer", name: Focus.phase ? Focus.clock : "Focus", on: Focus.on, run: () => go(() => { Shell.arcadePage = 0; Shell.arcade = true; }) },
        { icon: "colorize", name: "Pick color", run: () => go(() => Shell.shot("color")) },
        { icon: "document_scanner", name: "Copy text", run: () => go(() => Shell.shot("text")) },
        { icon: "monitoring", name: "Monitor", run: () => go(() => Shell.monitoring = true) },
        { icon: "code", name: "Dev", run: () => go(() => Shell.dev = true) },
        { icon: "stadia_controller", name: "Emulator", on: Emu.running.length > 0, run: () => go(() => Shell.emulator = true) }]
    property var next: null
    // the panel leaves first, so it is not in the picture
    function go(f) { Shell.close(); Shell.later(f); }
    Repeater {
        model: root.tools.length
        Rectangle {
            id: tool
            required property int index
            readonly property var t: root.tools[index]
            readonly property bool on: t.on ?? false
            width: (root.width - root.spacing * (root.tools.length - 1)) / root.tools.length; height: root.height
            radius: on ? height / 2 : 18
            color: on ? Theme.accent : Theme.card
            Behavior on radius { Anim {} }
            Behavior on color { CAnim {} }
            Enter { of: tool; order: 4 + tool.index; dy: 40 }
            Column {
                anchors.centerIn: parent; spacing: 4
                Icon { anchors.horizontalCenter: parent.horizontalCenter; text: tool.t.icon; size: 21; filled: tool.on; color: tool.on ? Theme.accentText : Theme.accent }
                Label { anchors.horizontalCenter: parent.horizontalCenter; text: tool.t.name; color: tool.on ? Theme.accentText : Theme.variant; font.pixelSize: Theme.px(11) }
            }
            StateLayer { tint: tool.on ? Theme.accentText : Theme.text; onClicked: tool.t.run() }
        }
    }
}
