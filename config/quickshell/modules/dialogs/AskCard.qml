import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import qs.config
import qs.components
import qs.modules.auth
import qs.modules.settings

// A question on a card. Permission and "open with" wait for you; a note of Hyprland leaves the rest of the screen usable.
PanelWindow {
    id: win
    property var q: ({})
    property bool open: true
    signal answer(var a)
    readonly property bool waits: q.kind !== "note"
    readonly property bool apps: q.kind === "apps"
    readonly property real since: Date.now()
    function late(f) { if (Date.now() - since > 500) f(); }       // not for a key you were typing anyway
    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region { item: win.waits ? stage : card }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "ararya-dialog"
    WlrLayershell.keyboardFocus: !open ? WlrKeyboardFocus.None : waits ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand

    Item {
        id: stage
        anchors.fill: parent
        focus: true
        property bool made: false
        property real p: made && win.open ? 1 : 0
        Behavior on p { Anim { type: win.open ? Anim.Spatial : Anim.Accel; duration: (win.open ? 620 : 240) * Config.speed } }
        Component.onCompleted: { made = true; if (find.visible) find.take(); else forceActiveFocus(); }
        Keys.onPressed: ev => { if (ev.key === Qt.Key_Escape && win.waits) { win.answer(null); ev.accepted = true; } else nav.press(ev); }
        Keys.onReleased: ev => nav.release(ev)
        Rectangle { anchors.fill: parent; visible: win.waits; color: "black"; opacity: 0.55 * Math.min(1, stage.p) }
        MouseArea { anchors.fill: parent; enabled: win.waits; hoverEnabled: true }

        Rectangle {
            id: card
            anchors.centerIn: parent
            width: win.apps ? 560 : 440; height: body.implicitHeight + 52
            radius: 32 + (1 - Math.min(1, stage.p)) * 80
            color: Theme.base
            border { width: 1; color: Theme.line }
            opacity: Math.min(1, stage.p * 1.6)
            transform: [Scale { origin.x: card.width / 2; origin.y: card.height / 2; xScale: 0.6 + 0.4 * stage.p; yScale: 0.5 + 0.5 * stage.p }, Translate { y: 90 * (1 - stage.p) }]

            Column {
                id: body
                x: 26; y: 26; width: parent.width - 52; spacing: 16
                Item {
                    id: badge
                    Enter { of: badge; order: 1; dy: 0; zoom: 0.3 }
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 72; height: 72
                    Cookie { anchors.fill: parent; color: win.waits ? Theme.selected : Qt.alpha(Theme.critical, 0.2); NumberAnimation on rotation { from: 0; to: 360; duration: 16000; loops: Animation.Infinite; running: win.open && !Config.calm } }
                    Icon { anchors.centerIn: parent; size: 31; filled: true; color: win.waits ? Theme.selectedText : Theme.critical; text: win.apps ? "apps" : win.waits ? (/camera/i.test(win.q.icon + win.q.title) ? "videocam" : /micro|audio/i.test(win.q.icon + win.q.title) ? "mic" : /locat/i.test(win.q.icon + win.q.title) ? "location_on" : /screen/i.test(win.q.title) ? "screenshot_monitor" : "verified_user") : "hourglass_bottom" }
                }
                Column {
                    id: words
                    Enter { of: words; order: 2; zoom: 1 }
                    width: parent.width; spacing: 6
                    Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight; bold: true; font.pixelSize: Theme.px(21); text: win.apps ? "Open with" : win.q.title || "Permission" }
                    Label { visible: text !== ""; width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideMiddle; color: Theme.variant; text: win.apps ? win.q.what.split("/").pop() || win.q.what : win.q.sub || (win.waits ? "" : win.q.body) }
                    Label { visible: win.waits && text !== ""; width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; maximumLineCount: 8; elide: Text.ElideRight; color: Theme.dim; text: win.q.body ?? "" }
                }
                Field { id: find; visible: win.apps; width: parent.width; implicitHeight: 44; radius: 22; color: Theme.card; hint: "Search apps"; Keys.onReturnPressed: if (grid.found.length) win.late(() => win.answer({ app: grid.found[0].id })) }
                Flickable {
                    visible: win.apps
                    width: parent.width; height: Math.min(contentHeight, 300); contentHeight: grid.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
                    Grid {
                        id: grid
                        readonly property bool wide: find.text.trim() !== "" || (win.q.apps ?? []).length === 0
                        readonly property var found: {
                            if (!win.apps) return [];
                            const t = find.text.trim().toLowerCase(), all = [...DesktopEntries.applications.values];
                            const mine = win.q.apps.map(i => DesktopEntries.byId(i)).filter(e => e);
                            if (win.q.last) mine.sort((a, b) => (b.id === win.q.last) - (a.id === win.q.last));
                            const rest = wide ? all.filter(e => !mine.includes(e)).sort((a, b) => a.name.localeCompare(b.name)) : [];
                            return mine.concat(rest).filter(e => e.name.toLowerCase().includes(t));
                        }
                        width: parent.width; columns: 4; spacing: 10
                        Repeater {
                            model: grid.found
                            Rectangle {
                                id: tile
                                required property var modelData
                                required property int index
                                Enter { of: tile; order: 3 + tile.index }
                                width: (grid.width - 30) / 4; height: 104; radius: 22; color: Theme.card
                                IconImage { anchors.horizontalCenter: parent.horizontalCenter; y: 16; implicitSize: 42; source: Quickshell.iconPath(tile.modelData.icon, "application-x-executable") }
                                Label { x: 8; width: parent.width - 16; y: 70; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: tile.modelData.name; font.pixelSize: Theme.px(12) }
                                StateLayer { navFirst: tile.index === 0; onClicked: win.late(() => win.answer({ app: tile.modelData.id })) }
                            }
                        }
                    }
                }
                Choices { id: extra; visible: list.length > 0; width: parent.width; list: win.q.choices ?? [] }
                Row {
                    id: foot
                    Enter { of: foot; order: 4; zoom: 1 }
                    anchors.horizontalCenter: win.apps ? undefined : parent.horizontalCenter
                    anchors.right: win.apps ? parent.right : undefined
                    spacing: 10
                    Repeater {
                        model: win.q.kind === "note" ? win.q.buttons : win.apps ? ["Cancel"] : [win.q.no, win.q.yes]
                        Btn {
                            required property string modelData
                            required property int index
                            readonly property bool stop: win.q.kind === "note" && /terminate|kill|close/i.test(modelData)
                            implicitHeight: 42; radius: 21; word: modelData
                            danger: stop; main: win.q.kind === "access" && index === 1 || win.q.kind === "note" && !stop
                            onClicked: win.late(() => win.answer(win.q.kind === "note" ? { button: modelData } : index === 1 ? { choices: extra.answer } : null))
                        }
                    }
                }
            }
        }
        Navigator { id: nav; within: card; eager: !win.apps }
    }
}
