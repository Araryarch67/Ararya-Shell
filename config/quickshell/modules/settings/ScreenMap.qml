import QtQuick
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services

// All screens drawn to scale. Drag one to where it stands on the desk.
Rectangle {
    id: root
    property string chosen: ""
    signal picked(string name)
    height: 270; radius: 20; color: Theme.card; clip: true
    property var rects: []                      // logical pixels
    property string held: ""
    function read() { if (held === "") rects = Displays.live.map(Displays.logical); }
    Component.onCompleted: read()
    Connections { target: Displays; function onListChanged() { root.read(); } }
    readonly property var box: {
        if (!rects.length) return { x: 0, y: 0, w: 1, h: 1 };
        const x = Math.min(...rects.map(r => r.x)), y = Math.min(...rects.map(r => r.y));
        return { x, y, w: Math.max(...rects.map(r => r.x + r.w)) - x, h: Math.max(...rects.map(r => r.y + r.h)) - y };
    }
    readonly property real fit: Math.min((width - 90) / box.w, (height - 84) / box.h, 0.115)
    property var hold: ({ fit: 1, x: 0, y: 0 })   // the drawing keeps still while something is dragged
    readonly property real k: held ? hold.fit : fit
    readonly property real ox: held ? hold.x : (width - box.w * fit) / 2 - box.x * fit
    readonly property real oy: held ? hold.y : (height - 14 - box.h * fit) / 2 - box.y * fit

    // a quiet grid behind them
    Repeater {
        model: Math.ceil(root.width / 26) * Math.ceil(root.height / 26)
        Rectangle { required property int index; readonly property int n: Math.ceil(root.width / 26); x: 13 + (index % n) * 26; y: 13 + Math.floor(index / n) * 26; width: 2; height: 2; radius: 1; color: Theme.surface }
    }
    // where it would land
    Rectangle {
        id: ghost
        property var to: null
        visible: to !== null
        x: to ? root.ox + to.x * root.k : 0; y: to ? root.oy + to.y * root.k : 0
        width: to ? to.w * root.k : 0; height: to ? to.h * root.k : 0
        radius: 12; color: "transparent"; border { width: 2; color: Theme.accent }
        Behavior on x { enabled: ghost.visible; Anim { type: Anim.FastSpatial } }
        Behavior on y { enabled: ghost.visible; Anim { type: Anim.FastSpatial } }
    }
    Repeater {
        model: Displays.live.map(m => m.name)
        Item {
            id: scr
            required property string modelData
            readonly property var m: Displays.list.find(x => x.name === modelData) ?? null
            readonly property var r: root.rects.find(x => x.id === modelData) ?? { x: 0, y: 0, w: 100, h: 100 }
            readonly property bool on: root.chosen === modelData
            readonly property bool moving: root.held === modelData
            readonly property real round: Math.min(11, height / 5)
            readonly property real badge: Math.max(16, Math.min(28, height - 12, width - 12))
            property real dx: 0
            property real dy: 0
            x: root.ox + r.x * root.k + dx; y: root.oy + r.y * root.k + dy
            width: r.w * root.k; height: r.h * root.k
            z: moving ? 3 : on ? 2 : 1
            scale: moving ? 1.04 : 1
            Behavior on scale { Anim { type: Anim.FastSpatial } }
            Behavior on x { enabled: root.held === ""; Anim {} }
            Behavior on y { enabled: root.held === ""; Anim {} }
            Behavior on width { Anim {} }
            Behavior on height { Anim {} }
            ClippingRectangle {
                anchors { fill: parent; margins: 2 }
                radius: scr.round; color: Theme.surface
                Image { anchors.fill: parent; source: Wallpapers.url(Wallpapers.picture(Wallpapers.current)); sourceSize.width: 420; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                Rectangle { anchors.fill: parent; color: Theme.base; opacity: scr.on ? 0.35 : 0.6; Behavior on opacity { Anim { type: Anim.Effects } } }
            }
            Rectangle { anchors { fill: parent; margins: 1 } radius: scr.round + 1; color: "transparent"; border { width: scr.on ? 2.5 : 1; color: scr.on ? Theme.accent : Theme.dim } }
            Column {
                anchors.centerIn: parent; width: parent.width - 12; spacing: 3
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: scr.badge; height: width; radius: scr.on ? width * 0.36 : width / 2; color: scr.on ? Theme.accent : Theme.surface
                    Behavior on radius { Anim { type: Anim.FastSpatial } }
                    Label { anchors.centerIn: parent; text: scr.m ? Displays.number(scr.m) : ""; bold: true; font.pixelSize: Theme.px(Math.min(13, scr.badge * 0.56)); color: scr.on ? Theme.accentText : Theme.text }
                }
                Label { width: parent.width; visible: scr.height > 58 && scr.width > 70; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: scr.m ? Displays.label(scr.m) : ""; bold: true; font.pixelSize: Theme.px(12); color: Theme.text }
                Label { width: parent.width; visible: scr.height > 90 && scr.width > 70; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: scr.m ? `${scr.m.width} \u00d7 ${scr.m.height}` : ""; font.pixelSize: Theme.px(11); color: Theme.variant }
            }
            MouseArea {
                anchors.fill: parent
                readonly property bool navStop: true
                readonly property int navRadius: 12
                function press() { root.picked(scr.modelData); }
                property point from
                cursorShape: Displays.live.length > 1 ? (pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor) : Qt.PointingHandCursor
                preventStealing: true
                function target() { const all = root.rects.map(r => r.id === scr.modelData ? Object.assign({}, r, { x: r.x + scr.dx / root.k, y: r.y + scr.dy / root.k }) : r); return Displays.settle(all, scr.modelData); }
                onPressed: ev => { from = mapToItem(root, ev.x, ev.y); root.picked(scr.modelData); }
                onPositionChanged: ev => {
                    if (!pressed || Displays.live.length < 2) return;
                    const p = mapToItem(root, ev.x, ev.y);
                    if (root.held === "" && Math.abs(p.x - from.x) + Math.abs(p.y - from.y) < 5) return;
                    if (root.held === "") { root.hold = { fit: root.fit, x: root.ox, y: root.oy }; root.held = scr.modelData; }
                    scr.dx = p.x - from.x; scr.dy = p.y - from.y;
                    // settle() starts again at 0,0: draw the result where the other screens are now
                    const to = target(), base = root.rects.find(r => r.id !== scr.modelData), moved = to.find(r => r.id === base.id), me = to.find(r => r.id === scr.modelData);
                    ghost.to = { x: me.x + base.x - moved.x, y: me.y + base.y - moved.y, w: me.w, h: me.h };
                }
                function drop(keep) {
                    if (root.held === "") return;
                    const to = target(), same = !keep || to.every(r => { const o = root.rects.find(q => q.id === r.id); return o.x === r.x && o.y === r.y; });
                    ghost.to = null; root.held = ""; scr.dx = 0; scr.dy = 0;
                    if (!same) { root.rects = to; Displays.place(to); }
                }
                onReleased: drop(true)
                onCanceled: drop(false)
            }
        }
    }
    Label { anchors { left: parent.left; leftMargin: 18; bottom: parent.bottom; bottomMargin: 12 } color: Theme.dim; font.pixelSize: Theme.px(12); text: Displays.live.length > 1 ? "Drag the screens to match your desk" : Displays.mode === "mirror" ? (Displays.list.length > 2 ? "All" : "Both") + " screens show the same" : Displays.second ? "Only one screen is on in this mode" : "Connect another screen to arrange them here" }
    Btn { anchors { right: parent.right; bottom: parent.bottom; margins: 10 } icon: "pin"; word: "Show numbers"; onClicked: Displays.name() }
}
