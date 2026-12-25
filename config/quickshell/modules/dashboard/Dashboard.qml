import QtQuick
import qs.config
import qs.components
import qs.services

// Tabs above, one page below: the old page leaves at once, the new one slides in a little.
// The idea of tabs over a page comes from caelestia-shell (GPL-3.0)
Item {
    id: root
    readonly property var tabs: [
        { name: "Dashboard", glyph: "dashboard" },
        { name: "Media", glyph: "queue_music" },
        { name: "Performance", glyph: "speed" }
    ]
    property int made: 0      // memicu hitung ulang setelah halaman dibuat
    property int now: 0       // the page on screen, and the side the last one came from
    property int way: 1
    function turn() { if (Shell.tab === now) return; way = Shell.tab > now ? 1 : -1; now = Shell.tab; }
    Component.onCompleted: turn()
    Connections { target: Shell; function onTabChanged() { root.turn(); } }
    readonly property int swift: 240 * Config.speed      // the same as the drawer around it
    readonly property Item page: made > 0 ? pages.itemAt(now) : null
    readonly property real pw: page?.implicitWidth ?? 0
    readonly property real ph: page?.implicitHeight ?? 0
    implicitWidth: pw
    implicitHeight: bar.height + 16 + ph

    property bool ready: false
    Timer { interval: 80; running: true; onTriggered: root.ready = true }
    property real viewW: pw
    Behavior on viewW { enabled: root.ready; Anim { type: Anim.Decel; duration: root.swift } }

    focus: true
    Keys.onReleased: ev => nav.release(ev)
    Navigator { id: nav; eager: false }
    Keys.onPressed: ev => {
        if (nav.on || ev.key === Qt.Key_Down) { if (!nav.on) { nav.move(0, 1); ev.accepted = true; return; } if (nav.press(ev)) return; }
        if (ev.key === Qt.Key_Right || ev.key === Qt.Key_Tab) Shell.tab = Math.min(tabs.length - 1, Shell.tab + 1);
        else if (ev.key === Qt.Key_Left || ev.key === Qt.Key_Backtab) Shell.tab = Math.max(0, Shell.tab - 1);
        else return;
        ev.accepted = true;
    }

    Item {
        id: bar
        x: (root.width - width) / 2
        width: root.viewW
        height: 56
        readonly property real tabW: width / root.tabs.length
        Repeater {
            model: root.tabs
            Rectangle {
                id: tab
                required property var modelData
                required property int index
                readonly property bool current: Shell.tab === index
                x: index * bar.tabW
                y: 2
                width: bar.tabW; height: 48
                radius: 12
                color: "transparent"
                Column {
                    anchors.centerIn: parent
                    Icon { anchors.horizontalCenter: parent.horizontalCenter; text: tab.modelData.glyph; size: 20; color: tab.current ? Theme.accent : Theme.variant }
                    Label { anchors.horizontalCenter: parent.horizontalCenter; text: tab.modelData.name; color: tab.current ? Theme.accent : Theme.variant }
                }
                StateLayer {
                    navFirst: tab.current
                    tint: tab.current ? Theme.accent : Theme.text
                    onClicked: Shell.tab = tab.index
                    onWheel: wheel => Shell.tab = Math.max(0, Math.min(root.tabs.length - 1, Shell.tab + (wheel.angleDelta.y < 0 ? 1 : -1)))
                }
            }
        }
        Rectangle { y: 55; width: parent.width; height: 1; color: Theme.line }
        Item {
            y: 52; height: 3
            width: 62
            clip: true
            property real mark: root.now       // counted in tabs, so it does not chase the width of the bar
            Behavior on mark { enabled: root.ready; Anim { type: Anim.Decel; duration: root.swift } }
            x: bar.tabW * mark + (bar.tabW - width) / 2
            Rectangle { width: parent.width; height: 6; radius: 3; color: Theme.accent }
        }
    }

    Item {
        x: (root.width - width) / 2
        y: bar.height + 16
        width: root.viewW
        height: 560
        clip: true
        Repeater {
            id: pages
            onItemAdded: root.made++
            model: [dash, media, perf]
            Loader {
                id: leaf
                required property var modelData
                required property int index
                readonly property bool on: root.now === index
                sourceComponent: modelData
                x: (parent.width - width) / 2
                visible: opacity > 0
                opacity: 0           // set by hand: a binding would show the new page for a moment before it fades in
                Component.onCompleted: if (on) opacity = 1
                transform: Translate { id: shift }
                onOnChanged: {
                    come.stop(); go.stop();
                    if (!root.ready) { opacity = on ? 1 : 0; return; }
                    if (on) { opacity = 0; shift.x = Config.calm ? 0 : 36 * root.way; come.start(); } else go.start();
                }
                ParallelAnimation {
                    id: come
                    Anim { target: shift; property: "x"; to: 0; type: Anim.Decel; duration: root.swift }
                    SequentialAnimation {
                        PauseAnimation { duration: 50 * Config.fade }      // the old page is gone first
                        Anim { target: leaf; property: "opacity"; to: 1; type: Anim.Effects; duration: 160 * Config.fade }
                    }
                }
                Anim { id: go; target: leaf; property: "opacity"; to: 0; type: Anim.Effects; duration: 60 * Config.fade }
            }
        }
    }
    Component { id: dash; Dash {} }
    Component { id: media; MediaTab {} }
    Component { id: perf; Performance {} }
}
