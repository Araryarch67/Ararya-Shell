import QtQuick
import qs.config
import qs.components

// Pilihan bersebelahan; options: [{ name, value }]
SetRow {
    id: root
    property string key
    property var options: []
    signal picked()
    Rectangle {
        width: line.width + 6; height: 36; radius: 18
        color: Theme.surface
        Rectangle {
            id: pill
            readonly property Item at: { const n = root.options.findIndex(o => o.value === Config.s[root.key]); return opts.count > n && n >= 0 ? opts.itemAt(n) : null; }
            property bool ready: false
            Timer { running: true; interval: 100; onTriggered: pill.ready = true }
            visible: !!at
            x: 3 + (at?.x ?? 0); y: 3; width: at?.width ?? 0; height: 30; radius: 15
            color: Theme.accent
            Behavior on x { enabled: pill.ready; Anim {} }
            Behavior on width { enabled: pill.ready; Anim {} }
        }
        Row {
            id: line
            x: 3; y: 3
            Repeater {
                id: opts
                model: root.options
                Rectangle {
                    id: opt
                    required property var modelData
                    readonly property bool on: Config.s[root.key] === modelData.value
                    width: name.implicitWidth + 26; height: 30; radius: 15
                    color: "transparent"
                    Label { id: name; anchors.centerIn: parent; text: opt.modelData.name; bold: opt.on; color: opt.on ? Theme.accentText : Theme.variant }
                    StateLayer { onClicked: { if (!opt.on) { Config.s[root.key] = opt.modelData.value; root.picked(); } } }
                }
            }
        }
    }
}
