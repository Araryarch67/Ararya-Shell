import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services
import qs.modules.settings

// Clean up: everything safe with one button, the rest only when you pick it
Item {
    id: root
    Component.onCompleted: { Cleaner.freed = 0; Cleaner.error = ""; Cleaner.refresh(); }
    readonly property var chosen: Cleaner.chosen
    readonly property real gain: Cleaner.sum(chosen.length ? chosen : Cleaner.safe)
    readonly property var rows: {
        const safe = Cleaner.items.filter(i => i.safe), rest = Cleaner.items.filter(i => !i.safe), out = [];
        if (safe.length) out.push({ id: "head:safe", head: "Safe to clean", note: "Comes back by itself when something needs it" }, ...safe);
        if (rest.length) out.push({ id: "head:rest", head: "Look first", note: "Never part of Clean all" }, ...rest);
        return out;
    }
    Label { text: "Clean up"; bold: true; font.pixelSize: Theme.px(24) }
    Label { y: 34; text: Cleaner.total ? `${Cleaner.human(Cleaner.free)} free of ${Cleaner.human(Cleaner.total)}` : ""; color: Theme.dim }

    Rectangle {
        id: top
        y: 68; width: parent.width; height: 96; radius: 26; color: Theme.card
        Rectangle { x: 20; anchors.verticalCenter: parent.verticalCenter; width: 56; height: 56; radius: 20; color: Theme.selected
            Icon { anchors.centerIn: parent; size: 27; filled: true; color: Theme.selectedText; text: Cleaner.freed && !Cleaner.running ? "check" : "cleaning_services" } }
        Column {
            anchors { left: parent.left; leftMargin: 94; right: go.left; rightMargin: 16; verticalCenter: parent.verticalCenter } spacing: 2
            Label {
                width: parent.width; elide: Text.ElideRight; bold: true; font.pixelSize: Theme.px(18)
                text: Cleaner.running ? "Cleaning" : root.chosen.length ? `${root.chosen.length} picked, ${Cleaner.human(root.gain)}` : Cleaner.freed ? `${Cleaner.human(Cleaner.freed)} cleaned` : !Cleaner.known ? "Looking" : root.gain ? `${Cleaner.human(root.gain)} can go` : "Nothing to clean"
            }
            Label {
                width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight; font.pixelSize: Theme.px(12); color: Cleaner.error ? Theme.critical : Theme.dim
                text: Cleaner.error || (Cleaner.running ? Cleaner.now || "The system's part, with your password" : root.chosen.length ? "Deleted for good, not to the Trash" : "Caches, old packages and reports. Your own files are not in it")
            }
        }
        Row {
            id: go
            anchors { right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter } spacing: 8
            Btn { visible: root.chosen.length > 0 && !Cleaner.running; implicitHeight: 46; radius: 23; word: "Pick none"; onClicked: Cleaner.picked = {} }
            HoldButton { id: hold; visible: root.chosen.length > 0 && !Cleaner.running; icon: "delete_forever"; word: "Hold to delete"; onHeld: { fill = 0; Cleaner.clean(root.chosen); } }
            Btn { visible: !root.chosen.length && !Cleaner.running && Cleaner.safe.length > 0; implicitHeight: 46; radius: 23; main: true; icon: "cleaning_services"; word: "Clean all"; onClicked: Cleaner.clean(Cleaner.safe) }
        }
    }

    ListView {
        id: list
        anchors { top: top.bottom; topMargin: 12; bottom: strip.top; bottomMargin: strip.there ? 12 : 0; left: parent.left; right: parent.right }
        clip: true; spacing: 6; boundsBehavior: Flickable.StopAtBounds
        model: ScriptModel { values: root.rows; objectProp: "id" }
        displaced: Transition { Anim { property: "y" } }
        remove: Transition { Anim { property: "opacity"; to: 0; type: Anim.Effects } Anim { property: "x"; to: 80; type: Anim.Effects } }
        delegate: Item {
            id: row
            required property var modelData
            required property int index
            readonly property bool head: !!modelData.head
            readonly property bool on: !head && !!Cleaner.picked[modelData.id] && !modelData.used
            width: list.width; height: head ? 38 : 60
            Row {
                visible: row.head; x: 6; anchors { bottom: parent.bottom; bottomMargin: 4 } spacing: 10
                Label { text: row.modelData.head ?? ""; bold: true; color: Theme.accent }
                Label { text: row.modelData.note ?? ""; color: Theme.dim; font.pixelSize: Theme.px(12); anchors.verticalCenter: parent.verticalCenter }
            }
            Rectangle {
                visible: !row.head; anchors.fill: parent; radius: 20; color: row.on ? Theme.selected : Theme.card; opacity: row.modelData.used ? 0.55 : 1
                Behavior on color { CAnim {} }
                StateLayer { enabled: !row.modelData.used && !Cleaner.running; onClicked: Cleaner.pick(row.modelData) }
                Rectangle {
                    x: 18; anchors.verticalCenter: parent.verticalCenter; width: 22; height: 22; radius: 7
                    color: row.on ? Theme.accent : "transparent"; border { width: row.on ? 0 : 2; color: Theme.dim }
                    Icon { anchors.centerIn: parent; text: row.modelData.used ? "lock" : "check"; size: row.modelData.used ? 13 : 16; color: row.modelData.used ? Theme.dim : Theme.accentText; scale: row.on || row.modelData.used ? 1 : 0; Behavior on scale { Anim { type: Anim.FastSpatial } } }
                }
                Icon { x: 58; anchors.verticalCenter: parent.verticalCenter; size: 21; text: row.modelData.icon ?? ""; color: row.on ? Theme.selectedText : Theme.variant }
                Column {
                    anchors { left: parent.left; leftMargin: 94; right: tail.left; rightMargin: 12; verticalCenter: parent.verticalCenter } spacing: 1
                    Label { width: parent.width; elide: Text.ElideRight; text: row.modelData.name ?? ""; font.pixelSize: Theme.px(14); color: row.on ? Theme.selectedText : Theme.text }
                    Label { width: parent.width; elide: Text.ElideRight; color: row.on ? Theme.selectedText : Theme.dim; font.pixelSize: Theme.px(12)
                        text: row.modelData.used ? `In use by ${row.modelData.used}. Close it first` : [row.modelData.what, row.modelData.short].filter(x => x).join("  \u00b7  ") }
                }
                Row {
                    id: tail
                    anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter } spacing: 8
                    IconButton { visible: row.modelData.safe === false && !!row.modelData.path; anchors.verticalCenter: parent.verticalCenter; icon: "folder_open"; tone: row.on ? Theme.selectedText : Theme.variant
                        onClicked: Quickshell.execDetached(["xdg-open", row.modelData.id === "trash" ? "trash:/" : row.modelData.path]) }
                    Label { anchors.verticalCenter: parent.verticalCenter; text: row.head ? "" : Cleaner.human(row.modelData.size); bold: true; font.pixelSize: Theme.px(15); color: row.on ? Theme.selectedText : Theme.accent }
                }
            }
        }
        footer: Item {
            width: list.width; height: 52
            Label { x: 6; anchors.verticalCenter: parent.verticalCenter; text: "Packages and builds inside your projects are in Ararya Dev"; color: Theme.dim; font.pixelSize: Theme.px(12) }
            Btn { anchors { right: parent.right; verticalCenter: parent.verticalCenter } icon: "arrow_forward"; word: "Open Ararya Dev"; onClicked: Shell.dev = true }
        }
    }
    Rara { anchors.centerIn: list; visible: Cleaner.items.length === 0; size: 100; mood: Cleaner.looking ? "work" : "sleep" }
    JobStrip { id: strip; anchors { left: parent.left; right: parent.right; bottom: parent.bottom } }
}
