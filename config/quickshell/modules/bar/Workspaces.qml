import QtQuick
import QtQuick.Shapes
import Quickshell.Hyprland
import qs.config
import qs.components

// Lima workspace per halaman. Yang aktif Pac-Man, yang berisi jendela hantu,
// yang kosong pelet. Pac-Man memakan titik yang dilewatinya.
Rectangle {
    id: root
    readonly property int count: Config.s.workspaces
    readonly property int cell: 32
    readonly property int stride: 36
    readonly property int activeId: Hyprland.focusedWorkspace?.id ?? 1
    readonly property int page: Math.floor((Math.max(1, activeId) - 1) / count) * count
    readonly property int activeIndex: Math.max(1, activeId) - 1 - page

    implicitWidth: Theme.barInner
    implicitHeight: count * cell + (count - 1) * (stride - cell) + 8
    radius: width / 2
    color: Theme.card
    Behavior on color { CAnim {} }

    function mid(i) { return 4 + i * stride + cell / 2; }

    Repeater {
        model: root.count - 1
        Food { required property int index; pacAt: pac.at; at: root.mid(index) + root.stride / 2; width: 3 }
    }
    Repeater {
        model: root.count
        Item {
            id: ws
            required property int index
            readonly property int wsId: root.page + index + 1
            readonly property var hypr: Hyprland.workspaces.values.find(w => w.id === wsId) ?? null
            readonly property bool active: root.activeId === wsId
            readonly property bool used: (hypr?.toplevels.values.length ?? 0) > 0
            anchors.fill: parent

            Food { pacAt: pac.at; at: root.mid(ws.index); width: 7; wanted: !ws.used; color: Theme.variant }
            Ghost {
                x: (root.width - width) / 2
                y: root.mid(ws.index) - height / 2
                width: 18; height: 18
                body: ws.hypr?.urgent ? Theme.critical : Theme.variant
                rotation: Theme.upright
                look: Math.sign(pac.at - root.mid(ws.index))
                scale: ws.used && !ws.active && Math.abs(pac.at - root.mid(ws.index)) > 15 ? 1 : 0
                opacity: scale > 0.01 ? 1 : 0
                Behavior on scale { Anim {} }
            }
            MouseArea {
                y: 4 + ws.index * root.stride
                width: root.width; height: root.cell
                cursorShape: Qt.PointingHandCursor
                onClicked: Hyprland.dispatch(`hl.dsp.focus({ workspace = ${ws.wsId} })`)
            }
        }
    }

    Shape {
        id: pac
        property real at: root.mid(root.activeIndex)
        property real mouth: 32
        property real turn: 90
        readonly property real r: 10
        x: (root.width - width) / 2
        y: at - height / 2
        width: 20; height: 20
        rotation: turn
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            fillColor: Theme.accent
            startX: pac.r; startY: pac.r
            PathAngleArc {
                moveToStart: false
                centerX: pac.r; centerY: pac.r; radiusX: pac.r; radiusY: pac.r
                startAngle: pac.mouth; sweepAngle: 360 - pac.mouth * 2
            }
            PathLine { x: pac.r; y: pac.r }
        }
        Behavior on turn { Anim { type: Anim.Effects } }
        // langsung bergerak begitu workspace berpindah; ikut setelan kecepatan animasi
        Behavior on at {
            NumberAnimation {
                id: walk
                duration: 280 * Config.speed
                easing.type: Easing.OutCubic
            }
        }
        SequentialAnimation {
            running: walk.running
            loops: Animation.Infinite
            alwaysRunToEnd: true
            NumberAnimation { target: pac; property: "mouth"; to: 2; duration: 45 }
            NumberAnimation { target: pac; property: "mouth"; to: 42; duration: 45 }
            onStopped: pac.mouth = 32
        }
    }
    property int before: activeIndex
    onActiveIndexChanged: {
        if (activeIndex !== before) pac.turn = activeIndex > before ? 90 : -90;
        before = activeIndex;
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        property int acc: 0
        onWheel: wheel => {
            acc += wheel.angleDelta.y;
            if (Math.abs(acc) < 120) return;
            const to = Math.max(1, root.activeId + (acc > 0 ? -1 : 1));
            acc = 0;
            Hyprland.dispatch(`hl.dsp.focus({ workspace = ${to} })`);
        }
    }
}
