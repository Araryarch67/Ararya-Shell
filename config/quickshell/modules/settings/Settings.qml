import QtQuick
import QtQuick.Effects
import Quickshell
import qs.config
import qs.components
import qs.services
import "../../services/pages.js" as Pages

// Jendela Ararya Shell Settings
FloatingWindow {
    id: win
    title: "Ararya Shell Settings"
    color: Theme.base
    property size fit: Shell.room(920, 640)
    implicitWidth: fit.width
    implicitHeight: fit.height
    minimumSize: fit     // ukuran tetap membuat Hyprland mengambangkannya
    maximumSize: fit
    onClosed: Shell.settings = false

    readonly property var pages: Pages.list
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
            width: parent.width - x - 16; height: parent.height - y - (strip.height > 1 ? strip.height + 28 : 0)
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
        JobStrip { id: strip; anchors { left: view.left; right: view.right; bottom: parent.bottom; bottomMargin: 16; rightMargin: 8 } }
        Navigator { id: nav }
    }
}
