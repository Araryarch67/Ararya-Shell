import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services
import qs.modules.settings

// Notification center: everything that came in, by app, with the buttons still working
FocusScope {
    id: root
    property real room: 900
    property bool slim: false       // in the corner, with the switches below
    readonly property bool none: Notifs.history.length === 0
    implicitWidth: 400
    implicitHeight: top.height + 14 + (none ? (slim ? 104 : 210) : Math.min(room - top.height - 14, body.height))
    focus: true
    Keys.onPressed: ev => nav.press(ev)
    Keys.onReleased: ev => nav.release(ev)
    Navigator { id: nav }
    SystemClock { id: clock; precision: SystemClock.Minutes }
    function ago(time) {
        const s = (clock.date.getTime() + 60000 - time) / 1000, d = new Date(time), day = new Date(clock.date); day.setHours(0, 0, 0, 0);
        if (s < 120) return "Now";
        if (s < 3600) return `${Math.floor(s / 60)} min`;
        if (time >= day.getTime()) return Sys.time(d);
        return time >= day.getTime() - 86400000 ? "Yesterday" : Qt.formatDate(d, "d MMM");
    }

    Column {
        id: top
        width: parent.width; spacing: 12
        Item {
            width: parent.width; height: 38
            Label { anchors.verticalCenter: parent.verticalCenter; x: 4; text: "Notifications"; bold: true; font.pixelSize: Theme.px(20) }
            Btn { anchors { right: parent.right; verticalCenter: parent.verticalCenter } visible: !root.none; color: Theme.card; icon: "clear_all"; word: "Clear all"; onClicked: Notifs.clear() }
        }
        Rectangle {
            id: calm
            visible: !root.slim
            width: parent.width; height: Notifs.dnd ? 104 : 58; radius: 22; clip: true
            color: Notifs.dnd ? Theme.selected : Theme.card
            Behavior on height { Anim {} }
            Behavior on color { CAnim {} }
            readonly property color ink: Notifs.dnd ? Theme.selectedText : Theme.text
            Icon { x: 18; y: 29 - height / 2; text: Notifs.dnd ? "do_not_disturb_on" : "notifications_active"; size: 22; filled: Notifs.dnd; color: Notifs.dnd ? Theme.selectedText : Theme.accent }
            Column {
                x: 54; y: 29 - height / 2; spacing: 1
                Label { text: "Do not disturb"; color: calm.ink; font.pixelSize: Theme.px(14) }
                Label { text: !Notifs.dnd ? "Notifications pop up as they come" : Notifs.until < 0 ? "They wait here, only critical ones pop up" : "Until " + Qt.formatTime(new Date(Notifs.until), "HH:mm"); color: calm.ink; opacity: 0.75; font.pixelSize: Theme.px(12) }
            }
            StateLayer { anchors.fill: undefined; width: parent.width; height: 58; onClicked: Notifs.quiet(Notifs.dnd ? 0 : -1) }
            Toggle { anchors.right: parent.right; anchors.rightMargin: 16; y: 17; on: Notifs.dnd; onToggled: Notifs.quiet(Notifs.dnd ? 0 : -1) }
            Row {
                id: spans
                x: 14; y: 60; spacing: 6
                opacity: Notifs.dnd ? 1 : 0
                Behavior on opacity { Anim { type: Anim.Effects } }
                readonly property int which: Notifs.until < 0 ? 2 : Notifs.until === Notifs.morning() ? 1 : 0
                Repeater {
                    model: ["1 hour", "Until 07:00", "Until I turn it off"]
                    Rectangle {
                        id: chip
                        required property string modelData
                        required property int index
                        readonly property bool on: spans.which === index
                        width: name.implicitWidth + 26; height: 32; radius: on ? 16 : 10
                        color: on ? Theme.accent : Qt.alpha(Theme.selectedText, 0.1)
                        Behavior on radius { Anim { type: Anim.FastSpatial } }
                        Behavior on color { CAnim {} }
                        Label { id: name; anchors.centerIn: parent; text: chip.modelData; font.pixelSize: Theme.px(12); color: chip.on ? Theme.accentText : Theme.selectedText }
                        StateLayer { enabled: Notifs.dnd; tint: name.color; onClicked: Notifs.quiet(chip.index === 0 ? Date.now() + 3600000 : chip.index === 1 ? Notifs.morning() : -1) }
                    }
                }
            }
        }
    }

    Flickable {
        id: flick
        anchors { top: top.bottom; topMargin: 14; bottom: parent.bottom; left: parent.left; right: parent.right }
        contentHeight: body.height
        clip: true; boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height + 1
        Column {
            id: body
            width: flick.width; spacing: 10
            move: Transition { Anim { property: "y" } }
            Repeater {
                model: ScriptModel { values: Notifs.apps }
                Rectangle {
                    id: group
                    required property string modelData
                    required property int index
                    readonly property var notes: Notifs.from(modelData)
                    readonly property var first: notes[0] ?? null
                    property bool wide: notes.includes(Notifs.replying)
                    readonly property bool leaving: notes.every(t => t.closing)
                    width: body.width; height: leaving ? 0 : inside.height + 20; radius: 24; clip: true
                    color: Theme.card
                    opacity: leaving ? 0 : 1
                    Behavior on height { Anim { duration: 300 * Config.speed } }
                    Behavior on opacity { Anim { type: Anim.Effects } }
                    Enter { of: group; order: group.index; dx: 50; dy: 0; zoom: 0.96; fade: false }
                    Column {
                        id: inside
                        y: 10; width: parent.width
                        Item {
                            width: parent.width; height: 36
                            Rectangle {
                                x: 14; anchors.verticalCenter: parent.verticalCenter; width: 28; height: 28; radius: 14
                                color: group.first?.critical ? Theme.critical : Theme.selected
                                Image { id: pic; anchors.centerIn: parent; width: 18; height: 18; source: group.first?.icon ?? ""; sourceSize: Qt.size(36, 36); asynchronous: true }
                                Icon { anchors.centerIn: parent; visible: pic.status !== Image.Ready; text: "notifications"; size: 16; filled: true; color: group.first?.critical ? Theme.base : Theme.selectedText }
                            }
                            Label { x: 52; anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, 200); elide: Text.ElideRight; text: group.modelData || "Other"; color: Theme.variant; bold: true; font.pixelSize: Theme.px(12) }
                            Row {
                                anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } spacing: 2
                                Rectangle {
                                    visible: group.notes.length > 1
                                    width: more.implicitWidth + 40; height: 28; radius: 14; color: Theme.surface
                                    Label { id: more; x: 12; anchors.verticalCenter: parent.verticalCenter; text: group.notes.length; bold: true; font.pixelSize: Theme.px(12); color: Theme.variant }
                                    Icon { anchors { right: parent.right; rightMargin: 7; verticalCenter: parent.verticalCenter } text: "expand_more"; size: 17; color: Theme.variant; rotation: group.wide ? 180 : 0; Behavior on rotation { Anim {} } }
                                    StateLayer { onClicked: group.wide = !group.wide }
                                }
                                IconButton { implicitWidth: 28; implicitHeight: 28; icon: "close"; size: 16; tone: Theme.variant; onClicked: Notifs.clearApp(group.modelData) }
                            }
                        }
                        Repeater {
                            model: ScriptModel { values: group.wide ? group.notes : group.notes.slice(0, 1) }
                            NoteRow { width: inside.width; age: root.ago(modelData.time) }
                        }
                    }
                }
            }
        }
    }
    Column {
        anchors { horizontalCenter: parent.horizontalCenter; top: top.bottom; topMargin: root.slim ? 6 : 56 } spacing: root.slim ? 10 : 24
        opacity: root.none ? 1 : 0; visible: opacity > 0
        Behavior on opacity { Anim { type: Anim.Effects } }
        Rara { anchors.horizontalCenter: parent.horizontalCenter; size: root.slim ? 54 : 72; mood: "sleep" }
        Label { anchors.horizontalCenter: parent.horizontalCenter; text: "All quiet in the arcade"; color: Theme.dim }
    }
}
