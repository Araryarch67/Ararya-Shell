import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services

// Tumpukan notifikasi yang tumbuh dari sudut kanan atas bingkai
Item {
    id: root
    property bool allowed: true      // disembunyikan sementara dashboard terbuka
    property alias panel: panel
    readonly property real full: list.height > 0.5 ? list.height + 10 : 0
    property real open: allowed ? 1 : 0
    readonly property bool shown: panel.height > 0.5
    anchors.fill: parent
    Behavior on open { Anim { type: Anim.Decel } }
    Binding { target: Notifs; property: "hold"; value: over.hovered || !root.allowed }

    Rectangle {
        id: panel
        visible: root.shown
        x: root.width - Theme.edgeR - width
        y: Theme.edgeT
        width: list.width + 16
        height: root.full * root.open
        color: Theme.base
        clip: true
        bottomLeftRadius: Math.min(Theme.radius, height)
        Behavior on color { CAnim {} }
        HoverHandler { id: over }
        Column {
            id: list
            x: 10; y: 6
            width: 340
            Repeater {
                model: ScriptModel { values: Notifs.list }
                ToastCard {}
            }
        }
    }
    Corner {
        size: Math.min(Theme.radius, panel.height)
        rotation: 90
        x: panel.x - size; y: Theme.edgeT
    }
    Corner {
        size: Math.min(Theme.radius, panel.height)
        rotation: 90
        x: root.width - Theme.edgeR - size; y: panel.y + panel.height
    }
}
