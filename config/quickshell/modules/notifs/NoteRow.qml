import QtQuick
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services

// One notification in the center. A click opens it, or shows all of its text.
Item {
    id: root
    required property var modelData
    readonly property var t: modelData
    property string age
    property bool full: false
    readonly property bool asked: !!t && Notifs.replying === t
    readonly property bool leaving: t?.closing ?? true
    readonly property bool pic: (t?.image ?? "") !== "" && image.status !== Image.Error
    property real p: 0
    height: (words.height + 18) * p
    clip: p < 1
    opacity: p
    Behavior on p { Anim { duration: 300 * Config.speed } }
    Component.onCompleted: p = Qt.binding(() => leaving ? 0 : 1)

    Rectangle {
        anchors { fill: parent; leftMargin: 6; rightMargin: 6 }
        radius: 16; color: "transparent"
        StateLayer {
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            cursorShape: root.t?.live && root.t.main || body.truncated || root.full ? Qt.PointingHandCursor : Qt.ArrowCursor
            remove: () => Notifs.forget(root.t)
            onClicked: mouse => {
                if (mouse?.button === Qt.MiddleButton) Notifs.forget(root.t);
                else if (root.t.live && root.t.main) { root.t.run(root.t.main); Shell.close(); }
                else root.full = !root.full && body.truncated;
            }
        }
    }
    HoverHandler { id: over }
    Rectangle { visible: (root.t?.time ?? 0) > Notifs.before; x: 13; y: 18; width: 6; height: 6; radius: 3; color: root.t?.critical ? Theme.critical : Theme.accent }
    Column {
        id: words
        x: 26; y: 9; spacing: 3
        width: parent.width - 26 - 18 - (root.pic ? 60 : 0)
        Item {
            width: parent.width; height: title.implicitHeight
            Label { id: title; width: parent.width - when.width - 10; elide: Text.ElideRight; text: root.t?.title || root.t?.app || "Notification"; font.pixelSize: Theme.px(14); bold: true; color: root.t?.critical ? Theme.critical : Theme.text }
            Label { id: when; anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: root.age; color: Theme.dim; font.pixelSize: Theme.px(11); opacity: over.hovered ? 0 : 1; Behavior on opacity { Anim { type: Anim.Effects } } }
            IconButton { anchors { right: parent.right; rightMargin: -5; verticalCenter: parent.verticalCenter } implicitWidth: 24; implicitHeight: 24; icon: "close"; size: 14; tone: Theme.variant; visible: opacity > 0; opacity: over.hovered ? 1 : 0; Behavior on opacity { Anim { type: Anim.Effects } } onClicked: Notifs.forget(root.t) }
        }
        Label { id: body; width: parent.width; visible: text !== ""; text: root.t?.body ?? ""; textFormat: Text.StyledText; linkColor: Theme.accent; color: Theme.variant; wrapMode: Text.Wrap; maximumLineCount: root.full ? 30 : 2; elide: Text.ElideRight }
        Flow {
            visible: (root.t?.live ?? false) && root.t.actions.length > 0 && !root.asked
            width: parent.width; topPadding: 6; spacing: 6
            Repeater {
                model: root.t?.actions ?? []
                Rectangle {
                    id: act
                    required property var modelData
                    property string word
                    Component.onCompleted: word = modelData.text
                    width: Math.min(words.width, say.implicitWidth + 26); height: 30; radius: 15; color: Theme.surface
                    Label { id: say; anchors.centerIn: parent; width: Math.min(implicitWidth, words.width - 26); elide: Text.ElideRight; text: act.word; font.pixelSize: Theme.px(12) }
                    StateLayer { onClicked: { const r = act.modelData.reply; root.t.run(act.modelData); if (!r) Shell.close(); } }
                }
            }
        }
        Item {
            visible: root.asked
            width: parent.width; height: 46
            Rectangle {
                y: 8; width: parent.width; height: 38; radius: 19; color: Theme.surface
                border { width: 1.5; color: Theme.accent }
                Label { x: 16; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 60; elide: Text.ElideRight; visible: line.text === ""; text: root.t?.hint ?? ""; color: Theme.dim }
                TextInput {
                    readonly property bool navStop: true
                    id: line
                    x: 16; width: parent.width - 60; anchors.verticalCenter: parent.verticalCenter
                    clip: true; selectByMouse: true
                    color: Theme.text; selectionColor: Theme.accent; selectedTextColor: Theme.accentText
                    font { family: Theme.textFont; pixelSize: Theme.px(13); weight: Font.Medium; variableAxes: ({ wght: 500 }) }
                    onAccepted: root.t.answer(text)
                    Keys.onEscapePressed: Notifs.replying = null
                }
                IconButton { anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter } implicitWidth: 30; implicitHeight: 30; color: line.text.trim() ? Theme.accent : "transparent"; tone: line.text.trim() ? Theme.accentText : Theme.dim; icon: "send"; size: 16; onClicked: root.t.answer(line.text) }
            }
        }
    }
    // the drawer takes the focus once it is made, so ask a little later
    Timer { id: take; running: root.asked; interval: 80; onTriggered: line.forceActiveFocus() }
    ClippingRectangle {
        visible: root.pic
        anchors { right: parent.right; rightMargin: 18 } y: 10
        width: 48; height: Math.max(36, Math.min(48, words.height - 2)); radius: 12; color: "transparent"
        Image { id: image; anchors.fill: parent; source: root.t?.image ?? ""; sourceSize: Qt.size(96, 96); fillMode: Image.PreserveAspectCrop; asynchronous: true }
    }
}
