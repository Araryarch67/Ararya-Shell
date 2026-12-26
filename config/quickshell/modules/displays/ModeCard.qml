import QtQuick
import qs.config
import qs.components
import qs.services

// One display mode with a small drawing of the screens that are really there
Rectangle {
    id: root
    required property var modelData
    required property int index
    property bool focused: false
    readonly property string mode: modelData.id
    readonly property bool on: Displays.mode === mode
    signal chosen()
    implicitWidth: many ? 310 : 148; implicitHeight: many ? 156 : 128
    radius: 20
    enabled: Displays.second || mode === "internal"
    opacity: enabled ? 1 : 0.4
    color: on ? Theme.selected : Theme.card
    border { width: focused ? 2 : 0; color: Theme.accent }
    Behavior on color { CAnim {} }

    // From six screens on the cards are twice as wide (two beside each other), so every screen keeps its shape and size
    readonly property bool many: Displays.drawn.length > 5
    readonly property var plan: stands(Displays.drawn)
    function stands(all) {
        const line = many ? 11 : 5, cut = all.length > 3 ? Math.ceil(all.length / 2) : all.length;
        const size = s => { const h = s.laptop ? 24 : s.ratio < 1 ? 36 : 31; return { s, w: Math.min(62, h * s.ratio), h }; };
        const rows = [all.slice(0, cut), all.slice(cut)].filter(r => r.length).map(r => r.map(size));
        const wide = r => r.reduce((a, b) => a + b.w, 0) + 9 * (r.length - 1), high = r => Math.max(...r.map(b => b.h)) + 9;
        const k = Math.min(1, area.width / Math.max(...rows.map(wide)), (area.height - line * (rows.length - 1)) / rows.reduce((a, r) => a + high(r), 0));
        const tall = rows.reduce((a, r) => a + high(r) * k, 0) + line * (rows.length - 1), out = [];
        let y = (area.height - tall) / 2;
        for (const r of rows) {
            let x = (area.width - wide(r) * k) / 2; y += high(r) * k;
            for (const b of r) { out.push({ s: b.s, x, y: y - (b.h + 9) * k, w: b.w * k, h: b.h * k, k }); x += (b.w + 9) * k; }
            y += line;
        }
        return out;
    }
    Item {
        id: area
        anchors.horizontalCenter: parent.horizontalCenter
        y: 12; width: root.many ? parent.width - 32 : Math.min(144, parent.width - 24); height: root.many ? 102 : 72
        Repeater {
            model: root.plan.length
            Item {
                id: one
                required property int index
                readonly property var p: root.plan[index] ?? { s: {}, x: 0, y: 0, w: 0, h: 0, k: 1 }
                readonly property bool lit: root.mode === "internal" ? !!p.s.own : !p.s.off && (root.mode !== "external" || !p.s.own)
                readonly property color ink: lit ? Theme.accent : Theme.dim
                x: p.x; y: p.y; width: p.w; height: p.h
                Rectangle {
                    anchors.fill: parent
                    radius: 5 * one.p.k; color: one.lit ? Theme.accent : "transparent"
                    border { width: one.lit ? 0 : 1.5; color: Theme.dim }
                    Behavior on color { CAnim {} }
                    Label { anchors.centerIn: parent; visible: one.lit; text: root.mode === "mirror" ? "1" : one.p.s.num ?? ""; bold: true; color: Theme.accentText; font.pixelSize: Theme.px(Math.max(9.5, 12 * one.p.k)) }
                }
                Rectangle { visible: !one.p.s.laptop; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height; width: 4 * one.p.k; height: 6 * one.p.k; color: one.ink }
                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height + (one.p.s.laptop ? 2 : 6) * one.p.k; width: one.p.s.laptop ? parent.width + 8 * one.p.k : Math.min(20 * one.p.k, parent.width); height: Math.max(2, 3 * one.p.k); radius: height / 2; color: one.ink }
            }
        }
    }
    Label {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 8; bottomMargin: 18 }
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: root.modelData.name; bold: root.on
        font.pixelSize: Theme.px(12)
        color: root.on ? Theme.selectedText : Theme.text
    }
    StateLayer { onClicked: root.chosen() }
}
