import QtQuick
import QtQuick.Effects
import Quickshell
import qs.config
import qs.components
import qs.services
import qs.modules.settings

// Frame of the Ararya apps: name and pages on the left, the page on the right.
// pages: [{ name, icon, badge, body: Component }]
FloatingWindow {
    id: win
    property var pages: []
    property int page: 0
    property int wide: 1000
    property int tall: 660
    property string mood: "idle"
    property string says                      // Rara, in the corner
    property alias heading: slot.data         // right of the title
    property Item item: body.item
    signal quit()
    // a page with "part" starts a new block, under that word
    readonly property var tabsAt: { let y = 0; return pages.map(p => { if (p.part) y += 34; const at = y; y += 47; return at; }); }
    color: Theme.base
    property size fit: Shell.room(wide, tall)
    Component.onCompleted: fit = fit       // stays as it opened
    implicitWidth: fit.width; implicitHeight: fit.height
    minimumSize: fit; maximumSize: fit   // a fixed size makes Hyprland float it
    onClosed: quit()

    FocusScope {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: win.quit()
        Keys.onReleased: ev => nav.release(ev)
        Keys.onPressed: ev => {
            if (nav.press(ev)) return;
            if (!(ev.modifiers & Qt.ControlModifier) || ev.key !== Qt.Key_Tab && ev.key !== Qt.Key_Backtab) return;
            win.page = (win.page + (ev.key === Qt.Key_Tab ? 1 : win.pages.length - 1)) % win.pages.length;
            ev.accepted = true;
        }
        Row {
            x: 24; y: 24; spacing: 10
            Logo { size: 20 }
            Label { text: win.title; bold: true; font.pixelSize: Theme.px(17); height: 24; verticalAlignment: Text.AlignVCenter }
        }
        Item {
            x: 14; y: 72; width: 196
            Rectangle {
                id: pill
                property real head: win.tabsAt[win.page] ?? 0
                property real foot: head0 + 44
                readonly property real head0: win.tabsAt[win.page] ?? 0
                property int last: 0
                readonly property bool down: win.page > last
                y: head; height: Math.max(20, foot - head); width: parent.width; radius: 22
                color: Theme.selected
                Behavior on head { Anim { type: Anim.Decel; duration: (pill.down ? 420 : 240) * Config.speed } }
                Behavior on foot { Anim { type: Anim.Decel; duration: (pill.down ? 240 : 420) * Config.speed } }
            }
            Repeater {
                model: win.pages.length
                Rectangle {
                    id: tab
                    required property int index
                    readonly property var p: win.pages[index]
                    readonly property bool on: win.page === index
                    Enter { of: tab; order: tab.index; dx: -30; dy: 0; zoom: 1 }
                    y: win.tabsAt[index] ?? 0; width: 196; height: 44; radius: 22; color: "transparent"
                    Label { visible: !!tab.p.part; x: 16; y: -22; text: tab.p.part ?? ""; color: Theme.dim; font.pixelSize: Theme.px(12) }
                    Icon { x: 16; anchors.verticalCenter: parent.verticalCenter; text: tab.p.icon; size: 20; filled: tab.on; color: tab.on ? Theme.selectedText : Theme.variant }
                    Label { x: 48; width: 96; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; text: tab.p.name; bold: tab.on; font.pixelSize: Theme.px(14); color: tab.on ? Theme.selectedText : Theme.variant }
                    Rectangle {
                        visible: (tab.p.badge ?? 0) > 0
                        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        width: Math.max(22, n.implicitWidth + 12); height: 22; radius: 11; color: Theme.accent
                        Label { id: n; anchors.centerIn: parent; text: tab.p.badge ?? ""; bold: true; color: Theme.accentText; font.pixelSize: Theme.px(11) }
                    }
                    StateLayer { navFirst: tab.on; onClicked: win.page = tab.index }
                }
            }
        }
        Says { id: rara; visible: win.says !== ""; x: 18; width: 188; y: parent.height - implicitHeight - 26; mood: win.mood; words: win.says; Enter { of: rara; order: 5; dy: 40 } }
        Label { id: titled; x: 236; y: 22; text: win.pages[win.page]?.title ?? win.pages[win.page]?.name ?? ""; bold: true; font.pixelSize: Theme.px(24) }
        Row { id: slot; anchors { right: parent.right; rightMargin: 24; verticalCenter: titled.verticalCenter } spacing: 8 }
        Loader {
            id: body
            x: 230; y: 70; width: parent.width - x - 24; height: parent.height - y - 20 - (strip.height > 1 ? strip.height + 12 : 0)
            focus: true
            sourceComponent: win.pages[win.page]?.body ?? null
            layer.enabled: enter.running && enter.p < 0.9
            layer.effect: MultiEffect { blurEnabled: true; blurMax: 32; blur: Math.max(0, 0.9 - enter.p) }
            onLoaded: { enter.dy = win.page >= pill.last ? 46 : -46; pill.last = win.page; enter.go(); name.go(); }
            Enter { id: enter; of: body; when: false; zoom: 1 }
            Enter { id: name; of: titled; when: false; dx: -24; dy: 0; zoom: 1 }
        }
        JobStrip { id: strip; anchors { left: body.left; right: body.right; bottom: parent.bottom; bottomMargin: 20 } }
        Navigator { id: nav }
    }
}
