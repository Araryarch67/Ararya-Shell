import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.components
import qs.services

// The mouse cursor for the whole desktop (scripts/cursor.py)
Group {
    id: root
    title: "Mouse cursor"
    property var kinds: []
    property string now
    property int size: 24
    property string going        // being put in place
    property string trouble
    readonly property string script: Quickshell.shellPath("scripts/cursor.py")
    function set(name, size) {
        if (put.running || !name) return;
        trouble = ""; going = name;
        put.command = ["python3", "-I", script, "set", name, String(size)]; put.running = true;
    }
    Process { id: look; running: true; command: ["python3", "-I", root.script, "list"]; stdout: StdioCollector { onStreamFinished: { try { const r = JSON.parse(text); if (r.error) root.trouble = r.error; else { root.kinds = r.rows; root.now = r.now; root.size = r.size; } } catch (e) {} } } }
    Process {
        id: put
        stdout: StdioCollector { onStreamFinished: { root.going = ""; try { const r = JSON.parse(text); if (r.error) root.trouble = r.error; else { root.now = r.now; root.size = r.size; look.running = true; } } catch (e) { root.trouble = "Stopped unexpectedly"; } } }
    }
    Item {
        width: parent?.width ?? 0; height: flow.height + 28
        Flow {
            id: flow
            x: 18; y: 14; width: parent.width - 36; spacing: 10
            readonly property int across: Math.max(2, Math.floor((width + spacing) / 190))
            Repeater {
                model: ScriptModel { values: root.kinds; objectProp: "id" }
                Rectangle {
                    id: card
                    required property var modelData
                    readonly property bool on: root.now === modelData.id
                    width: Math.floor((flow.width - (flow.across - 1) * flow.spacing) / flow.across); height: 92
                    radius: on ? 26 : 16; color: on ? Theme.selected : Theme.surface
                    Behavior on color { CAnim {} }
                    Behavior on radius { Anim { type: Anim.FastSpatial } }
                    Image { anchors.horizontalCenter: parent.horizontalCenter; y: 10; width: Math.min(168, parent.width - 16); height: width / 4; source: Files.url(card.modelData.picture); fillMode: Image.PreserveAspectFit; smooth: true; mipmap: true }
                    Label { anchors { left: parent.left; right: parent.right; leftMargin: 12; rightMargin: 12; bottom: parent.bottom; bottomMargin: 11 } horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: root.going === card.modelData.id ? (card.modelData.have ? "One moment" : "Fetching") : card.modelData.name; bold: card.on; color: card.on ? Theme.selectedText : Theme.variant; font.pixelSize: Theme.px(12) }
                    Icon { visible: card.on || !card.modelData.have; anchors { right: parent.right; top: parent.top; margins: 8 } text: card.on ? "check_circle" : "download"; size: 16; color: card.on ? Theme.selectedText : Theme.dim }
                    StateLayer { radius: card.radius; onClicked: root.set(card.modelData.id, root.size) }
                }
            }
        }
    }
    SetRow {
        title: "Cursor size"; note: root.trouble || "Apps that are open may need to be opened again"
        Chips { anchors.verticalCenter: parent.verticalCenter; width: 330; value: root.size; onPicked: v => root.set(root.now, v); options: [{ name: "Small", value: 20 }, { name: "Normal", value: 24 }, { name: "Large", value: 32 }, { name: "Huge", value: 48 }] }
    }
}
