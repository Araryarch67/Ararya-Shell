import QtQuick
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services

// Satu notifikasi. Klik untuk membuka, geser ke kanan untuk menutup.
Item {
    id: root
    required property var modelData
    readonly property var t: modelData
    readonly property int gap: 8
    property real room: 0           // 0 sampai 1: tempat yang disediakan di daftar
    width: 340
    height: (card.height + gap) * room
    readonly property bool gone: t?.gone ?? true

    property real grow: 0
    SequentialAnimation {
        id: unfold
        PauseAnimation { duration: 230 * Config.s.speed }
        Anim { target: root; property: "grow"; to: 1; duration: 620 * Config.s.speed; easing.bezierCurve: [0.3, 0.1, 0.1, 1.05, 0.6, 1.01, 0.75, 1, 0.9, 1, 1, 1] }
    }
    Component.onCompleted: { room = 1; card.x = 0; unfold.start(); }
    onGoneChanged: if (gone) { card.x = width + 40; room = 0; bye.start(); }
    Behavior on room { Anim { type: Anim.Decel; duration: 320 * Config.s.speed } }
    Timer { id: bye; interval: 340 * Config.s.speed + 20; onTriggered: Notifs.drop(root.t) }

    Rectangle {
        id: card
        x: root.width + 40
        width: root.width
        height: Math.max(56, words.implicitHeight) + 28
        radius: 20
        color: "transparent"
        opacity: Math.max(0, 1 - x / root.width)
        scale: 0.86 + 0.14 * Math.min(1, opacity)
        transformOrigin: Item.Right
        Behavior on x { enabled: !area.drag.active; Anim { duration: 450 * Config.s.speed } }

        Rectangle {
        id: skin
        anchors.right: parent.right
        width: 72 + (card.width - 72) * root.grow
        height: 72 + (card.height - 72) * Math.min(1, root.grow)
        radius: 36 - 16 * Math.min(1, root.grow)
        color: Theme.card
        clip: true
        MouseArea {
            id: area
            width: card.width; height: card.height
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
            drag { target: card; axis: Drag.XAxis; minimumX: 0; filterChildren: true }
            property bool moved: false
            onPressed: moved = false
            onPositionChanged: if (drag.active) moved = true
            onReleased: if (moved) { if (card.x > 90) root.t.leave(true); else card.x = 0; }
            onClicked: mouse => {
                if (moved) return;
                if (mouse.button === Qt.LeftButton) root.t.run(root.t.main);
                else root.t.leave(true);
            }
            Rectangle {
                anchors.fill: parent; radius: skin.radius; color: Theme.text
                opacity: area.pressed ? 0.08 : (hover.hovered ? 0.04 : 0)
                Behavior on opacity { Anim { type: Anim.Effects } }
            }

            // gambar atau ikon aplikasi
            Rectangle {
                id: badge
                readonly property bool pic: (root.t?.image ?? "") !== ""
                readonly property bool app: !pic && (root.t?.icon ?? "") !== ""
                x: 14; y: 14
                width: 44; height: 44
                radius: pic ? 14 : 22
                color: root.t?.critical ? Theme.critical : Theme.selected
                ClippingRectangle {
                    anchors.fill: parent; visible: badge.pic
                    radius: 14; color: "transparent"
                    Image { anchors.fill: parent; source: root.t?.image ?? ""; sourceSize: Qt.size(88, 88); fillMode: Image.PreserveAspectCrop; asynchronous: true }
                }
                Image { anchors.centerIn: parent; visible: badge.app; width: 26; height: 26; source: root.t?.icon ?? ""; sourceSize: Qt.size(52, 52); asynchronous: true }
                Icon {
                    anchors.centerIn: parent
                    visible: !badge.pic && !badge.app
                    text: root.t?.critical ? "priority_high" : "notifications"
                    size: 22; filled: true
                    color: root.t?.critical ? Theme.base : Theme.selectedText
                }
            }

            Column {
                id: words
                x: 72 + 24 * (1 - root.grow); width: card.width - 88
                opacity: Math.max(0, root.grow * 2 - 1)
                y: Math.max(14, (card.height - implicitHeight) / 2)
                spacing: 2
                Item {
                    width: parent.width; height: name.implicitHeight
                    Label {
                        id: name
                        width: parent.width - 44; elide: Text.ElideRight
                        text: root.t?.title || root.t?.app || "Notifications"
                        bold: true; font.pixelSize: Theme.px(14)
                        color: root.t?.critical ? Theme.critical : Theme.text
                    }
                    Label {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        text: root.t ? Qt.formatTime(root.t.time, "HH:mm") : ""
                        color: Theme.dim; font.pixelSize: Theme.px(11)
                        opacity: hover.hovered ? 0 : 1
                        Behavior on opacity { Anim { type: Anim.Effects } }
                    }
                }
                Label {
                    width: parent.width
                    visible: text !== ""
                    text: root.t?.body ?? ""
                    textFormat: Text.StyledText
                    linkColor: Theme.accent
                    color: Theme.variant
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                    elide: Text.ElideRight
                }
                Label {
                    visible: text !== "" && (root.t?.title ?? "") !== ""
                    width: parent.width; elide: Text.ElideRight; topPadding: 2
                    text: root.t?.app ?? ""
                    color: Theme.dim; font.pixelSize: Theme.px(11)
                }
                Flow {
                    visible: (root.t?.actions.length ?? 0) > 0
                    width: parent.width
                    topPadding: 8; spacing: 8
                    Repeater {
                        model: root.t?.actions ?? []
                        Rectangle {
                            id: act
                            required property var modelData
                            required property int index
                            property string word
                            Component.onCompleted: word = modelData.text
                            width: Math.min(words.width, say.implicitWidth + 28); height: 32; radius: 16
                            color: index === 0 ? Theme.accent : Theme.selected
                            Label { id: say; anchors.centerIn: parent; width: Math.min(implicitWidth, words.width - 28); elide: Text.ElideRight; text: act.word; color: act.index === 0 ? Theme.accentText : Theme.selectedText }
                            StateLayer { tint: say.color; onClicked: root.t.run(act.modelData) }
                        }
                    }
                }
            }

            IconButton {
                anchors { right: parent.right; top: parent.top; margins: 7 }
                icon: "close"; size: 16; tone: Theme.variant
                visible: opacity > 0
                opacity: hover.hovered ? 1 : 0
                Behavior on opacity { Anim { type: Anim.Effects } }
                onClicked: root.t.leave(true)
            }
        }
        }
        HoverHandler { id: hover }
    }
}
