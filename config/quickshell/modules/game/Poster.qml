import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services

// The cover of a game. A square picture is an icon: it stands in the middle on its own colors, with the name under it, instead of being cut
ClippingRectangle {
    id: root
    property var game: ({ name: "", cover: "" })
    property bool named: true
    property bool square: false
    radius: 22; color: Theme.card
    Image {
        visible: root.square; anchors.centerIn: parent; width: root.height * 1.25; height: width
        source: root.square ? pic.source : ""; asynchronous: true; sourceSize: Qt.size(64, 64); fillMode: Image.PreserveAspectCrop
        layer.enabled: root.square; layer.effect: MultiEffect { blurEnabled: true; blurMax: 64; blur: 1; brightness: -0.25; autoPaddingEnabled: false }
    }
    Image {
        id: pic
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.square ? Math.round((root.height - height) * (root.named ? 0.4 : 0.5)) : 0
        width: root.square ? Math.round(root.width * 0.66) : root.width; height: root.square ? width : root.height
        source: root.game.cover ? Files.url(root.game.cover) : ""; fillMode: root.square ? Image.PreserveAspectFit : Image.PreserveAspectCrop
        asynchronous: true; mipmap: true; sourceSize.height: 640
        onStatusChanged: if (status !== Image.Loading) root.square = status === Image.Ready && implicitWidth > implicitHeight * 0.85 && implicitWidth < implicitHeight * 1.2
    }
    // a wide picture has no title on it, so the logo of the game goes over its lower part
    Rectangle { visible: sign.visible; anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: parent.height * 0.5; gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: Qt.alpha("black", 0.75) } } }
    Image {
        id: sign
        visible: !!root.game.logo && root.named && !root.square && status === Image.Ready
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 6 }
        width: root.width * 0.86; height: width * 0.6; fillMode: Image.PreserveAspectFit; verticalAlignment: Image.AlignBottom
        source: root.game.logo ? Files.url(root.game.logo) : ""; asynchronous: true; mipmap: true; sourceSize.width: 420
    }
    Label {
        visible: root.named && (!root.game.cover || root.square)
        anchors.horizontalCenter: parent.horizontalCenter; y: root.square ? pic.y + pic.height + 14 : Math.round((root.height - height) / 2)
        width: root.width - 24; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; maximumLineCount: root.square ? 2 : 5; elide: Text.ElideRight
        text: root.game.name; bold: true; color: root.square ? "white" : Theme.text; font.pixelSize: Theme.px(16)
    }
}
