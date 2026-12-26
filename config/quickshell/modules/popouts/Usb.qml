import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services
import qs.modules.settings

// What is plugged in: open it, and let go of it before you pull it out
Column {
    id: root
    width: 340
    spacing: 8
    property string asks: ""                   // the locked one whose password is being typed
    Component.onCompleted: { Usb.error = ""; Usb.wrong = ""; Usb.refresh(); }
    Connections { target: Usb; function onOpened() { Shell.close(); } }
    Head { title: "Plugged in"; IconButton { icon: "hard_drive"; onClicked: { Shell.close(); Shell.disks = true; } } }
    Label { visible: Usb.list.length === 0; text: "Nothing. You can pull it out."; color: Theme.dim }
    Repeater {
        model: ScriptModel { values: Usb.list; objectProp: "path" }
        Rectangle {
            id: card
            required property var modelData
            readonly property bool leaving: Usb.busy === modelData.path && Usb.doing === "eject"
            width: root.width; height: inner.implicitHeight + 20; radius: 20; color: Theme.card
            Column {
                id: inner
                x: 10; y: 10; width: parent.width - 20; spacing: 4
                Item {
                    width: parent.width; height: 40
                    Icon { x: 6; anchors.verticalCenter: parent.verticalCenter; text: Usb.icon(card.modelData); size: 22; color: Theme.accent }
                    Label { anchors { left: parent.left; leftMargin: 40; right: out.left; rightMargin: 8; verticalCenter: parent.verticalCenter } elide: Text.ElideRight; textFormat: Text.PlainText; text: card.modelData.name; bold: true; font.pixelSize: Theme.px(14) }
                    Btn { id: out; anchors { right: parent.right; verticalCenter: parent.verticalCenter } icon: card.leaving ? "hourglass_top" : "eject"; word: card.leaving ? "Finishing" : "Eject"; onClicked: Usb.eject(card.modelData) }
                }
                Repeater {
                    model: card.modelData.vols
                    Column {
                        id: vol
                        required property var modelData
                        width: inner.width; spacing: 6
                        Row2 {
                            width: parent.width; icon: vol.modelData.locked ? "lock" : "folder_open"; busy: Usb.busy === vol.modelData.path
                            title: vol.modelData.locked ? "Unlock" : card.modelData.vols.length > 1 && vol.modelData.name ? vol.modelData.name : "Open"; note: Usb.about(vol.modelData)
                            onClicked: if (vol.modelData.locked) { root.asks = vol.modelData.path; word.take(); } else Usb.open(vol.modelData)
                        }
                        Field { id: word; visible: root.asks === vol.modelData.path; x: 8; width: parent.width - 16; echoMode: TextInput.Password; hint: "Its password, then Enter"; wrong: Usb.wrong === vol.modelData.path; onSent: if (text) { Usb.unlock(vol.modelData, text); text = ""; } }
                    }
                }
                Label { visible: card.modelData.vols.length === 0; leftPadding: 6; width: parent.width; wrapMode: Text.Wrap; text: "Nothing on it can be read. Ararya Disks can format it."; color: Theme.dim; font.pixelSize: Theme.px(12) }
                Label { visible: Usb.wrong === card.modelData.path || card.modelData.vols.some(v => v.path === Usb.wrong); leftPadding: 6; width: parent.width; wrapMode: Text.Wrap; textFormat: Text.PlainText; text: Usb.error; color: Theme.critical; font.pixelSize: Theme.px(12) }
            }
        }
    }
}
