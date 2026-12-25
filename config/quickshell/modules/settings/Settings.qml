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
        { id: "network", name: "Wi-Fi and internet", icon: "wifi", file: "PageNetwork.qml", part: "System", find: "network ethernet vpn hotspot campus eduroam enterprise dns ip password iwd" },
        { id: "bluetooth", name: "Bluetooth", icon: "bluetooth", file: "PageBluetooth.qml", find: "headphones mouse controller pair" },
        { id: "sound", name: "Sound", icon: "volume_up", file: "PageSound.qml", find: "audio volume microphone speaker equalizer" },
        { id: "displays", name: "Displays", icon: "desktop_windows", file: "PageDisplays.qml", find: "monitor screen resolution hz scale hdmi night light rotation" },
        { id: "power", name: "Power and battery", icon: "battery_charging_full", file: "PagePower.qml", find: "charge brightness sleep lock idle performance" },
        { id: "drivers", name: "Drivers", icon: "memory", file: "PageDrivers.qml", find: "nvidia intel amd gpu vulkan opengl graphics firmware" },
        { id: "gaming", name: "Gaming", icon: "sports_esports", file: "PageGaming.qml", find: "steam proton wine" },
        { id: "apps", name: "Default apps", icon: "apps", file: "PageApps.qml", find: "browser video image open with" },
        { id: "system", name: "Date and system", icon: "schedule", file: "PageSystem.qml", find: "time zone clock hostname name keyboard" },
        { id: "look", name: "Appearance", icon: "palette", file: "PageLook.qml", part: "Look", find: "font radius animation motion" },
        { id: "colors", name: "Colors", icon: "wallpaper", file: "PageColor.qml", find: "theme matugen catppuccin everblush gruvbox" },
        { id: "bar", name: "Bar", icon: "dock_to_right", file: "PageBar.qml", find: "workspace pacman tray clock" },
        { id: "panels", name: "Panels", icon: "dashboard", file: "PagePanel.qml", find: "notifications clipboard recorder dashboard updates" },
        { id: "visualizer", name: "Visualizer", icon: "graphic_eq", file: "PageVisualizer.qml", find: "music bars" },
        { id: "lock", name: "Lock screen", icon: "lock", file: "PageLock.qml", find: "login sddm" },
        { id: "shortcuts", name: "Shortcuts", icon: "keyboard", file: "PageShortcuts.qml", part: "Desktop", find: "keys binds" },
        { id: "hyprland", name: "Hyprland", icon: "water_drop", file: "PageHyprland.qml", find: "window rules gaps border blur input touchpad gestures" },
        { id: "terminal", name: "Terminal", icon: "terminal", file: "PageTerm.qml", find: "kitty font opacity" },
        { id: "about", name: "About", icon: "info", file: "PageAbout.qml", find: "version reset" }
    ]
    readonly property int page: Math.max(0, pages.findIndex(p => p.id === Shell.settingsPage))
    readonly property var rows: { let y = 0; return pages.map(p => { if (p.part) y += y ? 40 : 26; const at = y; y += 43; return at; }); }
    function turn(n) { Shell.settingsPage = pages[(page + n + pages.length) % pages.length].id; }

    Item {
        anchors.fill: parent
        focus: true
        Keys.onReleased: ev => nav.release(ev)
        Keys.onPressed: ev => {
            if (nav.press(ev)) return;
            if (ev.key === Qt.Key_Escape) Shell.settings = false;
            else if (ev.key === Qt.Key_Tab && ev.modifiers & Qt.ControlModifier) win.turn(1);
            else if (ev.key === Qt.Key_Backtab && ev.modifiers & Qt.ControlModifier) win.turn(-1);
            else return;
            ev.accepted = true;
        }

        // navigasi
        Row {
            x: 24; y: 24; spacing: 10
            Logo { size: 20 }
            Label { text: "Ararya Shell"; bold: true; font.pixelSize: Theme.px(17); height: 24; verticalAlignment: Text.AlignVCenter }
        }
        Field {
            id: find
            readonly property var hits: { const q = text.trim().toLowerCase(); return q === "" ? [] : win.pages.map((p, i) => ({ p, i })).filter(x => (x.p.name + " " + x.p.find).toLowerCase().split(/\s+/).some(w => w.startsWith(q)) || x.p.name.toLowerCase().includes(q)).map(x => x.i); }
            x: 14; y: 62; width: 196; height: 38; radius: 19; color: Theme.card; hint: "Search"
            onSent: if (hits.length) { Shell.settingsPage = win.pages[hits[0]].id; text = ""; }
        }
        Flickable {
            id: slide
            x: 14; y: 110; width: 196; height: parent.height - y - 10
            clip: true; boundsBehavior: Flickable.StopAtBounds
            contentHeight: side.height
            function follow() { const y = win.rows[win.page]; const to = Math.max(0, Math.min(contentHeight - height, y < contentY + 30 ? y - 60 : y > contentY + height - 70 ? y - height + 100 : contentY)); if (to !== contentY) { glide.to = to; glide.restart(); } }
            Anim { id: glide; target: slide; property: "contentY"; type: Anim.Decel }
            Connections { target: win; function onPageChanged() { slide.follow(); } }
            Component.onCompleted: Qt.callLater(follow)
        Item {
            id: side
            width: 196; height: win.rows[win.rows.length - 1] + 50
            Rectangle {
                id: pill
                // the leading edge moves first, so the pill stretches on its way
                property real head: win.rows[win.page]
                property real foot: win.rows[win.page] + 40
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
                    Enter { of: tab; order: Math.min(tab.index, 12); dx: -30; dy: 0; zoom: 1 }
                    y: win.rows[index]; width: side.width; height: 40; radius: 20
                    color: "transparent"
                    Label { visible: !!tab.modelData.part; x: 16; y: -22; text: tab.modelData.part ?? ""; color: Theme.dim; font.pixelSize: Theme.px(12) }
                    Item {
                        anchors.fill: parent
                        opacity: find.text.trim() === "" || find.hits.includes(tab.index) ? 1 : 0.25
                        Behavior on opacity { Anim { type: Anim.Effects } }
                        Icon { x: 16; anchors.verticalCenter: parent.verticalCenter; text: tab.modelData.icon; size: 19; filled: tab.on; color: tab.on ? Theme.selectedText : Theme.variant }
                        Label { x: 48; width: parent.width - 58; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; text: tab.modelData.name; bold: tab.on; font.pixelSize: Theme.px(14); color: tab.on ? Theme.selectedText : Theme.variant }
                    }
                    StateLayer { navFirst: tab.on; onClicked: { Shell.settingsPage = tab.modelData.id; find.text = ""; } }
                }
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
