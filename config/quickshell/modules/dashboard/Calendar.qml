import QtQuick
import qs.config
import qs.components

// Kalender dengan geser bulan; scroll untuk pindah, klik judul untuk kembali
Card {
    id: root
    property date today: new Date()
    property date target: new Date(today.getFullYear(), today.getMonth(), 1)
    property date shown: target
    property int dir: 1
    readonly property int offset: (shown.getDay() + 6) % 7
    readonly property var loc: Qt.locale("en_GB")
    implicitHeight: 16 + 32 + 4 + 22 + 4 + 6 * 29 + 12
    height: implicitHeight

    function go(n) {
        dir = n > 0 ? 1 : -1;
        target = n === 0 ? new Date(today.getFullYear(), today.getMonth(), 1) : new Date(target.getFullYear(), target.getMonth() + n, 1);
        slide.restart();
    }
    SequentialAnimation {
        id: slide
        ParallelAnimation {
            Anim { target: root; property: "shift"; to: -28 * root.dir; type: Anim.Effects }
            Anim { target: root; property: "fade"; to: 0; type: Anim.Effects; duration: 150 }
        }
        ScriptAction { script: { root.shown = root.target; root.shift = 28 * root.dir; } }
        ParallelAnimation {
            Anim { target: root; property: "shift"; to: 0 }
            Anim { target: root; property: "fade"; to: 1; type: Anim.Effects }
        }
    }
    property real shift: 0
    property real fade: 1

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: wheel => { if (!slide.running) root.go(wheel.angleDelta.y > 0 ? -1 : 1); }
    }
    IconButton { x: 16; y: 16; icon: "chevron_left"; size: 20; onClicked: root.go(-1) }
    IconButton { x: root.width - 48; y: 16; icon: "chevron_right"; size: 20; onClicked: root.go(1) }
    Rectangle {
        x: 56; y: 16; width: root.width - 112; height: 32
        radius: 16; color: "transparent"; clip: true
        Label {
            x: (parent.width - width) / 2 + root.shift
            anchors.verticalCenter: parent.verticalCenter
            opacity: root.fade
            text: root.loc.toString(root.shown, "MMMM yyyy")
            color: Theme.accent
            bold: true; font { pixelSize: Theme.px(15); capitalization: Font.Capitalize }
        }
        StateLayer { tint: Theme.accent; onClicked: root.go(0) }
    }
    readonly property real cw: (width - 32) / 7
    Repeater {
        model: ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
        Label {
            required property string modelData
            required property int index
            x: 16 + index * root.cw; y: 52
            width: root.cw; height: 22
            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
            text: modelData; font.pixelSize: Theme.px(12)
            color: index > 4 ? Theme.accent : Theme.text
        }
    }
    Repeater {
        model: 42
        Item {
            id: day
            required property int index
            readonly property date d: new Date(root.shown.getFullYear(), root.shown.getMonth(), index - root.offset + 1)
            readonly property bool now: d.toDateString() === root.today.toDateString()
            x: 16 + (index % 7) * root.cw + root.shift
            y: 78 + Math.floor(index / 7) * 29
            width: root.cw; height: 28
            opacity: root.fade
            // penanda hari ini berbentuk matahari, dari dua persegi bersudut bulat
            Repeater {
                model: day.now ? 3 : 0
                Rectangle {
                    required property int index
                    anchors.centerIn: parent
                    width: 24; height: 24; radius: 6
                    rotation: index * 30
                    color: Theme.accent
                }
            }
            Label {
                anchors.centerIn: parent
                text: day.d.getDate()
                bold: day.now; font { pixelSize: Theme.px(12) }
                color: day.now ? Theme.accentText : (day.index % 7 > 4 ? Theme.accent : Theme.variant)
                opacity: day.d.getMonth() === root.shown.getMonth() ? 1 : 0.4
            }
        }
    }
}
