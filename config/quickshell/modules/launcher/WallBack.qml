import QtQuick
import qs.config
import qs.components
import qs.services

// The back of a wallpaper card, which you see when you hold the card
Rectangle {
    id: root
    required property string path
    readonly property bool film: Wallpapers.moves(path)
    signal close()
    signal scrolled(int step)
    width: 280; height: 157.5; radius: 16
    color: Theme.card
    MouseArea { anchors.fill: parent; onClicked: root.close(); onWheel: w => root.scrolled(w.angleDelta.y > 0 ? -1 : 1) }

    component Line: Item {
        id: line
        property string icon
        property string word
        property bool on: false
        signal flip()
        width: 256; height: 34
        opacity: enabled ? 1 : 0.4
        Icon { x: 8; anchors.verticalCenter: parent.verticalCenter; text: line.icon; size: 18; filled: line.on; color: line.on ? Theme.accent : Theme.variant }
        Label { x: 36; anchors.verticalCenter: parent.verticalCenter; text: line.word; font.pixelSize: Theme.px(13) }
        StateLayer { radius: 12; onClicked: line.flip() }
        Toggle { anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter } on: line.on; onToggled: line.flip() }
    }
    Column {
        x: 12; anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        Item {
            width: 256; height: 32
            Label { x: 8; anchors.verticalCenter: parent.verticalCenter; text: root.film ? "Moving wallpaper" : "Wallpaper"; bold: true; font.pixelSize: Theme.px(13); color: Theme.accent }
            IconButton { anchors { right: parent.right; rightMargin: 2; verticalCenter: parent.verticalCenter } implicitWidth: 28; implicitHeight: 28; icon: "flip"; size: 17; tone: Theme.variant; onClicked: root.close() }
        }
        Line { icon: "push_pin"; word: "Pin to the front"; on: Wallpapers.pinned(root.path); onFlip: Wallpapers.pin(root.path) }
        Line { visible: root.film; icon: "play_arrow"; word: "Moves"; on: Wallpapers.lively(root.path); onFlip: Wallpapers.enliven(root.path, !on) }
        Line { visible: root.film; enabled: Config.s.wallMotion; icon: "battery_saver"; word: "Stands still on battery"; on: Config.s.wallBattery; onFlip: Config.s.wallBattery = !Config.s.wallBattery }
        Line { visible: !root.film; icon: "palette"; word: "Colors follow it"; on: Config.s.wallColors; onFlip: Config.s.wallColors = !Config.s.wallColors }
    }
}
