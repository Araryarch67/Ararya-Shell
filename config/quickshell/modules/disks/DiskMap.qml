import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services

// The disk as one bar. Every partition is a tank filled as far as it is used.
Item {
    id: root
    property string chosen: ""
    signal picked(string key)
    readonly property var list: Disks.view
    // small partitions keep a width one can hit; the big ones share the rest
    readonly property var places: {
        const gap = 6, least = 74, room = width - gap * (list.length - 1), out = {};
        let big = list.slice(), left = room;
        for (;;) {
            const sum = big.reduce((a, p) => a + p.size, 0), small = big.filter(p => p.size / sum * left < least);
            if (!small.length || small.length === big.length) { for (const p of big) out[p.key] = { w: small.length ? left / big.length : p.size / sum * left }; break; }
            for (const p of small) { out[p.key] = { w: least }; left -= least; }
            big = big.filter(p => !small.includes(p));
        }
        let x = 0;
        for (const p of list) { out[p.key].x = x; out[p.key].p = p; x += out[p.key].w + gap; }
        return out;
    }
    function tone(p) { return /btrfs|ext|xfs/.test(p.fs) ? Theme.accent : /fat|ntfs/.test(p.fs) ? Theme.accent2 : Theme.variant; }

    Repeater {
        model: ScriptModel { values: root.list.map(p => p.key) }
        Item {
            id: cell
            required property string modelData
            required property int index
            // keep the last known values while it is on its way out
            property var at: root.places[modelData] ?? null
            property var p: ({ kind: "free", size: 0, fs: "", label: "" })
            onAtChanged: if (at) p = at.p
            Component.onCompleted: { if (at) p = at.p; ready = true; }
            property bool ready: false
            readonly property bool free: p.kind === "free"
            readonly property bool on: root.chosen === modelData
            x: at?.x ?? 0; width: at?.w ?? 0; height: root.height
            Behavior on x { enabled: cell.ready; Anim {} }
            Behavior on width { enabled: cell.ready; Anim {} }
            Enter { of: cell; order: cell.index * 2; dy: 34; zoom: 0.8 }
            ClippingRectangle {
                anchors.fill: parent
                radius: cell.on ? 26 : 14
                color: cell.free ? "transparent" : Theme.card
                Behavior on radius { Anim { type: Anim.FastSpatial } }
                // how full it is
                Rectangle {
                    readonly property real part: cell.p.used ? Math.max(0.03, cell.p.used / (cell.p.size * 512)) : 0
                    property real level: 0
                    Component.onCompleted: level = Qt.binding(() => part)
                    Behavior on level { Anim { duration: 900 * Config.s.speed } }
                    visible: !cell.free
                    anchors.bottom: parent.bottom
                    width: parent.width; height: parent.height * level
                    color: root.tone(cell.p); opacity: 0.45
                }
                Rectangle { visible: !cell.free; width: parent.width; height: 5; color: root.tone(cell.p) }
                Column {
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12; topMargin: 16 }
                    spacing: 2
                    Label { width: parent.width; text: cell.free ? "Free" : Disks.name(cell.p); bold: true; elide: Text.ElideRight; color: cell.free ? Theme.dim : Theme.text; font.pixelSize: Theme.px(13) }
                    Label { width: parent.width; text: Disks.human(cell.p.size); elide: Text.ElideRight; color: Theme.dim; font.pixelSize: Theme.px(12) }
                }
                Icon { anchors { right: parent.right; bottom: parent.bottom; margins: 10 } visible: !cell.free && (!!cell.p.lock || !!cell.p.fresh || !!cell.p.changed); text: cell.p.fresh ? "add_circle" : cell.p.changed ? "edit" : "lock"; size: 16; color: cell.p.fresh || cell.p.changed ? Theme.accent : Theme.dim }
            }
            Rectangle { anchors.fill: parent; radius: cell.on ? 26 : 14; color: "transparent"; border { width: cell.on ? 2.5 : cell.free ? 1.5 : 0; color: cell.on ? Theme.accent : Theme.line } }
            StateLayer { radius: cell.on ? 26 : 14; onClicked: root.picked(cell.modelData) }
        }
    }
}
