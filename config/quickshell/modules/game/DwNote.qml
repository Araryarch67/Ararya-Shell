import QtQuick
import qs.config
import qs.components
import qs.services
import qs.modules.settings

// What the newest DW-Proton still needs from you, for the anime games
Rectangle {
    id: dn
    property var app              // the window of Ararya Game
    readonly property bool busy: dn.app.getter.running && dn.app.getter.tag.startsWith("dwproton")
    readonly property var who: dn.app.strays.map(g => g.name)
    readonly property bool wanted: dn.app.known && dn.app.anime.length > 0 && (busy || !dn.app.dw || dn.app.dwOld || who.length > 0 && !dn.app.changes)
    visible: wanted
    width: parent?.width ?? 0; height: 58; radius: 20; color: Theme.card
    Icon { id: mark; x: 18; anchors.verticalCenter: parent.verticalCenter; text: "layers"; size: 26; color: Theme.accent }
    Column {
        anchors { left: mark.right; leftMargin: 14; right: acts.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
        Label { width: parent.width; elide: Text.ElideRight; bold: true; text: dn.busy ? dn.app.getter.words : !dn.app.dw ? "Anime games need DW-Proton" : dn.app.dwOld ? `${dn.app.dwRow.tag} is out` : `${dn.who.join(", ")}: not on the newest DW-Proton yet` }
        Label { width: parent.width; elide: Text.ElideRight; color: Theme.dim; font.pixelSize: Theme.px(12); text: dn.busy ? "Your anime games move to it by themselves" : !dn.app.dw || dn.app.dwOld ? (dn.app.dwRow ? `${Files.size(dn.app.dwRow.size)}. Your anime games move to it by themselves` : "The one that fixes their videos and launchers") : dn.app.info.running ? "Steam has to close for a moment to save it" : "Saved in the settings of its shop" }
    }
    Row {
        id: acts
        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } spacing: 8
        HowFar { of: dn.app.getter; mine: dn.busy }
        Btn { visible: !dn.busy; enabled: !dn.app.getter.running && !dn.app.saver.running; main: true; icon: dn.app.dw && !dn.app.dwOld ? "check" : "download"; word: !dn.app.dw ? "Get it" : dn.app.dwOld ? "Update" : "Use it"; onClicked: !dn.app.dw || dn.app.dwOld ? dn.app.needDw() : dn.app.settle() }
    }
}
