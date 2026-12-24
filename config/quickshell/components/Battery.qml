import QtQuick
import qs.config
import qs.services

// Baterai bergaya garis, senada dengan ikon lain: bingkai tipis dan isian di dalamnya.
// upright: berdiri. Warna aksen berarti sedang dicolok.
Item {
    id: root
    property int level: Sys.battery
    property bool charging: Sys.plugged
    property bool low: Sys.low
    property bool upright: false
    property color tone: Theme.variant
    readonly property color fill: low ? Theme.critical : (charging ? Theme.accent : tone)
    readonly property real thick: Math.max(1.5, Math.min(width, height) * 0.075)
    readonly property real gap: thick + Math.max(1.5, thick * 0.9)
    readonly property real cap: Math.max(2, thick * 1.2)
    readonly property real part: Math.max(0.08, Math.min(1, level / 100))
    implicitWidth: upright ? 12 : 23
    implicitHeight: upright ? 21 : 12

    Rectangle {
        id: body
        y: root.upright ? root.cap + 1 : 0
        width: root.upright ? root.width : root.width - root.cap - 1
        height: root.upright ? root.height - root.cap - 1 : root.height
        radius: Math.min(width, height) * 0.3
        color: "transparent"
        border { width: root.thick; color: root.low ? Theme.critical : root.tone }
        Rectangle {
            readonly property real w: body.width - root.gap * 2
            readonly property real h: body.height - root.gap * 2
            x: root.gap
            y: root.gap + (root.upright ? h - height : 0)
            width: root.upright ? w : w * root.part
            height: root.upright ? h * root.part : h
            radius: Math.min(Math.max(1, body.radius - root.gap), width / 2, height / 2)
            color: root.fill
            Behavior on color { CAnim {} }
        }
        Bolt {
            visible: root.charging && Math.min(root.width, root.height) > 24
            // di tengah isian, atau di bagian kosong kalau isiannya sedikit
            readonly property real inner: (root.upright ? body.height : body.width) - root.gap * 2
            readonly property real middle: root.gap + inner * (root.level >= 40 ? root.part / 2 : (1 + root.part) / 2)
            x: (root.upright ? body.width / 2 : middle) - width / 2
            y: (root.upright ? body.height - middle : body.height / 2) - height / 2
            height: Math.min(root.width, root.height) * 0.5
            color: root.level >= 40 ? Theme.base : Theme.text
        }
    }
    Rectangle {
        x: root.upright ? (root.width - width) / 2 : root.width - width
        y: root.upright ? 0 : (root.height - height) / 2
        width: root.upright ? root.width * 0.42 : root.cap
        height: root.upright ? root.cap : root.height * 0.42
        radius: root.cap / 2
        color: root.low ? Theme.critical : root.tone
    }
}
