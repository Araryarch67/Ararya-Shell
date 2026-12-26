import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.config

// Keeps the edges of the screens free, so windows do not go under the bar and the frame. A small helper does it (scripts/zones.py),
// because a window here costs an OpenGL of its own, also with one pixel. Should the helper fail, these windows do it after all
Scope {
    id: root
    property bool plain: false
    readonly property string sizes: `${Theme.edgeL} ${Theme.edgeR} ${Theme.edgeT} ${Theme.edgeB}`
    onSizesChanged: if (helper.running) helper.write(sizes + "\n")
    Process {
        id: helper
        running: true; stdinEnabled: true
        command: ["setpriv", "--pdeathsig", "TERM", "python3", "-I", "-S", Quickshell.shellPath("scripts/zones.py")]
        onStarted: write(root.sizes + "\n")
        onExited: root.plain = true
    }
    component Zone: PanelWindow {
        color: "transparent"
        implicitWidth: 1
        implicitHeight: 1
        mask: Region {}
        WlrLayershell.namespace: "ararya-zone"
    }
    Variants {
        model: root.plain ? Quickshell.screens : []
        Scope {
            id: one
            required property var modelData
            Zone { screen: one.modelData; anchors.left: true; exclusiveZone: Theme.edgeL }
            Zone { screen: one.modelData; anchors.right: true; exclusiveZone: Theme.edgeR }
            Zone { screen: one.modelData; anchors.top: true; exclusiveZone: Theme.edgeT }
            Zone { screen: one.modelData; anchors.bottom: true; exclusiveZone: Theme.edgeB }
        }
    }
}
