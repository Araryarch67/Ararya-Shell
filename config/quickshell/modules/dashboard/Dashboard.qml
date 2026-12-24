import QtQuick
import qs.config
import qs.components
import qs.services

// Tab di atas, isi bergeser di bawahnya (pola Content/Tabs caelestia-shell, GPL-3.0)
Item {
    id: root
    readonly property var tabs: [
        { name: "Dashboard", glyph: "dashboard" },
        { name: "Media", glyph: "queue_music" },
        { name: "Performance", glyph: "speed" }
    ]
    property int made: 0      // memicu hitung ulang setelah halaman dibuat
    readonly property Item page: made > 0 ? pages.itemAt(Shell.tab) : null
    readonly property real pw: page?.implicitWidth ?? 0
    readonly property real ph: page?.implicitHeight ?? 0
    implicitWidth: pw
    implicitHeight: bar.height + 16 + ph

    property bool ready: false
    Timer { interval: 80; running: true; onTriggered: root.ready = true }
    property real viewW: pw
    Behavior on viewW { enabled: root.ready; Anim {} }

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
            x: bar.tabW * Shell.tab + (bar.tabW - width) / 2
            Behavior on x { enabled: root.ready; Anim {} }
            Rectangle { width: parent.width; height: 6; radius: 3; color: Theme.accent }
        }
    }

    Item {
        x: (root.width - width) / 2
        y: bar.height + 16
        width: root.viewW
        height: 560
        clip: true
        Row {
            spacing: 32
            x: -(root.page?.x ?? 0)
            Behavior on x { enabled: root.ready; Anim {} }
            Repeater {
                id: pages
                onItemAdded: root.made++
                model: [dash, media, perf]
                Loader { required property var modelData; sourceComponent: modelData }
            }
        }
    }
    Component { id: dash; Dash {} }
    Component { id: media; MediaTab {} }
    Component { id: perf; Performance {} }
}
