import QtQuick
import QtQuick.Effects
import Quickshell
import qs.config
import qs.components
import qs.services

// Jendela Ararya Shell Settings
FloatingWindow {
    id: win
    title: "Ararya Shell Settings"
    color: Theme.base
    implicitWidth: 920
    implicitHeight: 640
    minimumSize: Qt.size(920, 640)     // ukuran tetap membuat Hyprland mengambangkannya
    maximumSize: Qt.size(920, 640)
    onClosed: Shell.settings = false

    readonly property var pages: [
        { name: "Appearance", icon: "palette", file: "PageLook.qml" },
        { name: "Bar", icon: "dock_to_right", file: "PageBar.qml" },
        { name: "Panels", icon: "dashboard", file: "PagePanel.qml" },
        { name: "Displays", icon: "desktop_windows", file: "PageDisplays.qml" },
        { name: "Shortcuts", icon: "keyboard", file: "PageShortcuts.qml" },
        { name: "Terminal", icon: "terminal", file: "PageTerm.qml" },
        { name: "Colors", icon: "wallpaper", file: "PageColor.qml" },
        { name: "Visualizer", icon: "graphic_eq", file: "PageVisualizer.qml" },
        { name: "Gaming", icon: "sports_esports", file: "PageGaming.qml" },
        { name: "Hyprland", icon: "water_drop", file: "PageHyprland.qml" },
        { name: "Default apps", icon: "apps", file: "PageApps.qml" },
        { name: "Lock screen", icon: "lock", file: "PageLock.qml" },
        { name: "About", icon: "info", file: "PageAbout.qml" }
    ]
    readonly property int page: Shell.settingsPage

    Item {
        anchors.fill: parent
        focus: true
        Keys.onReleased: ev => nav.release(ev)
        Keys.onPressed: ev => {
            if (nav.press(ev)) return;
            if (ev.key === Qt.Key_Escape) Shell.settings = false;
            else if (ev.key === Qt.Key_Tab && ev.modifiers & Qt.ControlModifier) Shell.settingsPage = (win.page + 1) % win.pages.length;
            else if (ev.key === Qt.Key_Backtab && ev.modifiers & Qt.ControlModifier) Shell.settingsPage = (win.page + win.pages.length - 1) % win.pages.length;
            else return;
            ev.accepted = true;
        }

        // navigasi
        Row {
            x: 24; y: 24; spacing: 10
            Logo { size: 20 }
            Label { text: "Ararya Shell"; bold: true; font.pixelSize: Theme.px(17); height: 24; verticalAlignment: Text.AlignVCenter }
        }
        Item {
            id: side
            x: 14; y: 72; width: 196
            Rectangle {
                id: pill
                // the leading edge moves first, so the pill stretches on its way
                property real head: win.page * 43
                property real foot: win.page * 43 + 40
                property int last: 0
                readonly property bool down: win.page > last
                y: head; height: Math.max(20, foot - head)
                width: parent.width; radius: 20
                color: Theme.selected
                Behavior on head { Anim { type: Anim.Decel; duration: (pill.down ? 420 : 240) * Config.speed } }
                Behavior on foot { Anim { type: Anim.Decel; duration: (pill.down ? 240 : 420) * Config.speed } }
            }
            Repeater {
                model: win.pages
                Rectangle {
                    id: tab
                    required property var modelData
                    required property int index
                    readonly property bool on: win.page === index
                    Enter { of: tab; order: tab.index; dx: -30; dy: 0; zoom: 1 }
                    y: index * 43; width: side.width; height: 40; radius: 20
                    color: "transparent"
                    Icon { x: 16; anchors.verticalCenter: parent.verticalCenter; text: tab.modelData.icon; size: 19; filled: tab.on; color: tab.on ? Theme.selectedText : Theme.variant }
                    Label { x: 48; anchors.verticalCenter: parent.verticalCenter; text: tab.modelData.name; bold: tab.on; font.pixelSize: Theme.px(14); color: tab.on ? Theme.selectedText : Theme.variant }
                    StateLayer { navFirst: tab.on; onClicked: Shell.settingsPage = tab.index }
                }
            }
        }

        // isi
        Label { id: heading; x: 240; y: 22; text: win.pages[win.page].name; bold: true; font.pixelSize: Theme.px(24) }
        Flickable {
            id: view
            x: 224; y: 68
            width: parent.width - x - 16; height: parent.height - y
            clip: true
            contentHeight: page.height + 24
            boundsBehavior: Flickable.StopAtBounds
            Loader {
                id: page
                width: view.width
                source: win.pages[win.page].file
                layer.enabled: enter.running && enter.p < 0.9 && height < 2600
                layer.effect: MultiEffect { blurEnabled: true; blurMax: 32; blur: Math.max(0, 0.9 - enter.p) }
                onLoaded: { nav.still(); view.contentY = 0; enter.dy = win.page >= pill.last ? 46 : -46; pill.last = win.page; enter.go(); name.go(); rows.run(page.item); }
                Enter { id: enter; of: page; when: false; zoom: 1 }
                Enter { id: name; of: heading; when: false; dx: -24; dy: 0; zoom: 1 }
                Cascade { id: rows; dy: 30 }
                Connections { target: Shell; function onHyprSectionChanged() { view.contentY = 0; } }
            }
        }
        Navigator { id: nav }
    }
}
