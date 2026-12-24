import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.modules.settings

// Draw on a cut-out: pen, arrow, box, and hiding things behind coarse blocks
FocusScope {
    id: root
    required property Item photo         // the still picture of the whole screen
    required property var area           // in its pixels
    required property real k             // its pixels per unit on screen
    signal done(string file, string how)
    signal quit()
    property string tool: "pen"
    property color ink: "#ff5c5c"
    property var marks: []               // { tool, ink, pts: [x, y, …] } in units of the sheet
    property var live: null
    property bool busy: false
    readonly property real fit: Math.min(1, (width - 80) / sheet.width, (height - 190) / sheet.height)
    focus: true
    function undo() { marks = marks.slice(0, -1); }
    function save(how) {
        if (busy) return;
        busy = true;
        const file = `${Quickshell.env("XDG_RUNTIME_DIR")}/ararya-drawing-${Date.now()}.png`;
        const ok = sheet.grabToImage(r => { busy = false; if (r.saveToFile(file)) root.done(file, how); }, Qt.size(area.width, area.height));
        if (!ok) busy = false;
    }
    Keys.onPressed: ev => {
        const ctrl = ev.modifiers & Qt.ControlModifier;
        if (ev.key === Qt.Key_Escape) root.quit();
        else if (ctrl && ev.key === Qt.Key_Z) undo();
        else if (ctrl && ev.key === Qt.Key_C) save("copy");
        else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter || ctrl && ev.key === Qt.Key_S) save("save");
        else if (ev.key >= Qt.Key_1 && ev.key <= Qt.Key_4) tool = tools.model[ev.key - Qt.Key_1].id;
        else return;
        ev.accepted = true;
    }
    Rectangle { id: back; anchors.fill: parent; color: "#000000"; opacity: 0.72; NumberAnimation on opacity { from: 0.45; to: 0.72; duration: 300 } }
    MouseArea { anchors.fill: parent }

    Item {
        id: stage
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 36
        width: sheet.width; height: sheet.height
        scale: root.fit
        // starts where it was cut out
        property real go: 0
        NumberAnimation on go { to: 1; duration: 460 * Config.s.speed; easing.type: Easing.OutCubic }
        transform: Translate {
            x: (1 - stage.go) * (root.area.x / root.k + stage.width / 2 - root.width / 2)
            y: (1 - stage.go) * (root.area.y / root.k + stage.height / 2 - root.height / 2 - 36)
        }
        Rectangle { anchors { fill: parent; margins: -3 } radius: 6; color: "transparent"; border { width: 2; color: Theme.accent } }
        Item {
            id: sheet
            width: root.area.width / root.k; height: root.area.height / root.k
            clip: true
            Image { id: cut; x: -root.area.x / root.k; y: -root.area.y / root.k; width: root.photo.width; height: root.photo.height; source: root.photo.source; cache: false }
            Repeater {
                model: [...root.marks, ...(root.live ? [root.live] : [])].filter(m => m.tool === "hide")
                ShaderEffectSource {
                    required property var modelData
                    readonly property var p: modelData.pts
                    readonly property int n: p.length
                    readonly property real l: Math.max(0, Math.min(p[0], p[n - 2]))
                    readonly property real t: Math.max(0, Math.min(p[1], p[n - 1]))
                    x: l; y: t
                    width: Math.max(1, Math.min(sheet.width, Math.max(p[0], p[n - 2])) - l); height: Math.max(1, Math.min(sheet.height, Math.max(p[1], p[n - 1])) - t)
                    sourceItem: cut; smooth: false
                    sourceRect: Qt.rect(l - cut.x, t - cut.y, width, height)
                    textureSize: Qt.size(Math.max(1, Math.round(width / 16)), Math.max(1, Math.round(height / 16)))
                }
            }
            Canvas {
                id: paper
                anchors.fill: parent
                readonly property var all: [...root.marks, ...(root.live ? [root.live] : [])]
                onAllChanged: requestPaint()
                onPaint: {
                    const c = getContext("2d");
                    c.reset();
                    c.lineCap = c.lineJoin = "round";
                    for (const m of all) {
                        const p = m.pts, n = p.length;
                        if (m.tool === "hide" || n < 4 && m.tool !== "pen") continue;
                        c.strokeStyle = c.fillStyle = m.ink; c.lineWidth = 4;
                        c.beginPath();
                        if (m.tool === "pen") {
                            c.moveTo(p[0], p[1]);
                            if (n < 4) c.lineTo(p[0] + 0.1, p[1]);
                            for (let i = 2; i < n - 2; i += 2) c.quadraticCurveTo(p[i], p[i + 1], (p[i] + p[i + 2]) / 2, (p[i + 1] + p[i + 3]) / 2);
                            if (n >= 4) c.lineTo(p[n - 2], p[n - 1]);
                            c.stroke();
                        } else if (m.tool === "box") {
                            c.roundedRect(Math.min(p[0], p[n - 2]), Math.min(p[1], p[n - 1]), Math.abs(p[0] - p[n - 2]), Math.abs(p[1] - p[n - 1]), 8, 8);
                            c.stroke();
                        } else {
                            const x = p[n - 2], y = p[n - 1], a = Math.atan2(y - p[1], x - p[0]), far = Math.hypot(x - p[0], y - p[1]), h = Math.min(22, far * 0.6);
                            c.moveTo(p[0], p[1]); c.lineTo(x - Math.cos(a) * h * 0.7, y - Math.sin(a) * h * 0.7); c.stroke();
                            c.beginPath(); c.moveTo(x, y); c.lineTo(x - Math.cos(a - 0.5) * h, y - Math.sin(a - 0.5) * h); c.lineTo(x - Math.cos(a + 0.5) * h, y - Math.sin(a + 0.5) * h); c.closePath(); c.fill();
                        }
                    }
                }
            }
        }
        MouseArea {
            anchors.fill: sheet
            cursorShape: Qt.CrossCursor
            preventStealing: true
            onPressed: m => root.live = { tool: root.tool, ink: String(root.ink), pts: [m.x, m.y] }
            onPositionChanged: m => { if (!root.live) return; const p = root.live.pts; root.live = Object.assign({}, root.live, { pts: root.tool === "pen" ? [...p, m.x, m.y] : [p[0], p[1], m.x, m.y] }); }
            onReleased: { const l = root.live; root.live = null; if (l && (l.tool === "pen" || l.pts.length > 2)) root.marks = [...root.marks, l]; }
        }
    }

    Rectangle {
        id: bar
        anchors.horizontalCenter: parent.horizontalCenter
        y: 24; width: line.width + 24; height: 60; radius: 30; color: Theme.base
        Enter { of: bar; dy: -50; zoom: 0.9 }
        Row {
            id: line
            anchors.centerIn: parent; spacing: 6
            Repeater {
                id: tools
                model: [{ id: "pen", icon: "edit" }, { id: "arrow", icon: "arrow_outward" }, { id: "box", icon: "rectangle" }, { id: "hide", icon: "blur_on" }]
                IconButton {
                    required property var modelData
                    implicitWidth: 42; implicitHeight: 42
                    icon: modelData.icon; size: 20
                    color: root.tool === modelData.id ? Theme.selected : "transparent"
                    tone: root.tool === modelData.id ? Theme.selectedText : Theme.variant
                    onClicked: root.tool = modelData.id
                }
            }
            Item { width: 8; height: 1 }
            Repeater {
                model: ["#ff5c5c", "#ffd166", "#5ee08a", "#67b0e8", "#ffffff", "#111111"]
                Item {
                    id: dot
                    required property string modelData
                    readonly property bool on: Qt.colorEqual(root.ink, modelData)
                    width: 26; height: 42
                    opacity: root.tool === "hide" ? 0.35 : 1
                    Rectangle { anchors.centerIn: parent; width: dot.on ? 24 : 16; height: width; radius: width / 2; color: dot.modelData; border { width: dot.on ? 3 : 1; color: dot.on ? Theme.accent : Theme.line } Behavior on width { Anim { type: Anim.FastSpatial } } }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.ink = dot.modelData }
                }
            }
            Item { width: 8; height: 1 }
            IconButton { implicitWidth: 42; implicitHeight: 42; icon: "undo"; size: 20; tone: Theme.variant; enabled: root.marks.length > 0; onClicked: root.undo() }
            Btn { anchors.verticalCenter: parent.verticalCenter; implicitHeight: 42; radius: 21; icon: "content_copy"; word: "Copy"; onClicked: root.save("copy") }
            Btn { anchors.verticalCenter: parent.verticalCenter; implicitHeight: 42; radius: 21; main: true; icon: "check"; word: "Save"; onClicked: root.save("save") }
        }
    }
}
