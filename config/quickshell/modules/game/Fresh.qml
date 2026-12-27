import QtQuick
import qs.config
import qs.components
import qs.services
import qs.modules.settings

// Something an installer left in the Windows folder of a game, not on the shelf yet
Rectangle {
    id: root
    property var n: ({ name: "", icon: "", from: "" })
    signal added()
    signal refused()
    width: parent?.width ?? 0; height: 58; radius: 20; color: Theme.card
    Image { id: sign; x: 14; anchors.verticalCenter: parent.verticalCenter; width: 34; height: 34; source: root.n.icon ? Files.url(root.n.icon) : ""; sourceSize: Qt.size(68, 68); asynchronous: true }
    Icon { anchors.centerIn: sign; visible: sign.status !== Image.Ready; text: "sports_esports"; size: 26; color: Theme.accent }
    Column {
        anchors { left: sign.right; leftMargin: 14; right: does.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
        Label { width: parent.width; elide: Text.ElideRight; bold: true; text: root.n.name }
        Label { width: parent.width; elide: Text.ElideRight; color: Theme.dim; font.pixelSize: Theme.px(12); text: root.n.instead ? "Installed. It takes the place of its installer" : `Installed next to ${root.n.from}` }
    }
    Row {
        id: does
        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } spacing: 8
        Btn { color: Theme.surface; word: "Not this one"; onClicked: root.refused() }
        Btn { main: true; icon: "add"; word: "Add"; onClicked: root.added() }
    }
}
