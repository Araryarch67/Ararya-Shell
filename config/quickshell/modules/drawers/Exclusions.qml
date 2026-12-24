import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config

// Menyisakan ruang di tepi layar supaya jendela tidak tertutup bar dan bingkai
Scope {
    id: root
    required property var screen
    component Zone: PanelWindow {
        screen: root.screen
        color: "transparent"
        implicitWidth: 1
        implicitHeight: 1
        mask: Region {}
        WlrLayershell.namespace: "ararya-zone"
    }
    Zone { anchors.left: true; exclusiveZone: Theme.barWidth }
    Zone { anchors.right: true; exclusiveZone: Theme.frame }
    Zone { anchors.top: true; exclusiveZone: Theme.frame }
    Zone { anchors.bottom: true; exclusiveZone: Theme.frame }
}
