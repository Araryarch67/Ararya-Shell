import QtQuick
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services

Column {
    id: root
    spacing: 18
    Component.onCompleted: Wallpapers.refresh()
    Group {
        title: "Theme"
        Grid {
            id: themes
            x: 14; topPadding: 8; bottomPadding: 10
            columns: 4; spacing: 10
            readonly property real cell: (root.width - 28 - 30) / 4
            Repeater {
                model: [{ id: "wallpaper", name: "From wallpaper" }, ...Wallpapers.palettes]
                Rectangle {
                    id: tile
                    required property var modelData
                    required property int index
                    readonly property bool on: Config.s.palette === modelData.id
                    readonly property bool wall: modelData.id === "wallpaper"
                    Enter { of: tile; order: tile.index; dy: 20; zoom: 0.9; tilt: -30 }
                    width: themes.cell; height: 78; radius: on ? 24 : 16
                    color: wall ? Theme.surface : modelData.bg
                    border { width: on ? 3 : 1; color: on ? Theme.accent : Theme.line }
                    Behavior on radius { Anim { type: Anim.FastSpatial } }
                    Row {
                        x: 14; y: 15; spacing: -5
                        Repeater {
                            model: tile.wall ? [Theme.accent, Theme.accent2, Theme.selected, Theme.variant] : [tile.modelData.accent, tile.modelData.accent2, tile.modelData.accent3, tile.modelData.green, tile.modelData.red]
                            Rectangle { required property color modelData; width: 21; height: 21; radius: 11; color: modelData; border { width: 2; color: tile.color } }
                        }
                    }
                    Icon { anchors { right: parent.right; top: parent.top; margins: 14 } text: "check"; size: 18; color: tile.wall ? Theme.accent : tile.modelData.accent; scale: tile.on ? 1 : 0; Behavior on scale { Anim { type: Anim.FastSpatial } } }
                    Label { x: 14; y: 46; width: parent.width - 24; elide: Text.ElideRight; text: tile.modelData.name.replace("Catppuccin ", ""); bold: tile.on; color: tile.wall ? Theme.text : tile.modelData.text; font.pixelSize: Theme.px(12) }
                    StateLayer { tint: tile.wall ? Theme.text : tile.modelData.text; onClicked: if (!tile.on) Wallpapers.theme(tile.modelData.id) }
                }
            }
        }
    }
    Group {
        title: "Firefox"
        SetToggle { title: "In the style of the shell"; note: "Round tabs and these colors. Start Firefox again to see it"; key: "firefox" }
        SetToggle { visible: Config.s.firefox; title: "Only browsing"; note: "No widgets, news, ads, VPN offers or usage reports. Sync, translation and the chatbot in the sidebar stay. Website names are looked up at Cloudflare, encrypted"; key: "firefoxClean" }
    }
    Group {
        title: "Colors from wallpaper"
        visible: !Wallpapers.fixed
        SetChoice {
            title: "Color style"; key: "scheme"
            options: [{ name: "Soft", value: "scheme-tonal-spot" }, { name: "Neutral", value: "scheme-neutral" }, { name: "Vivid", value: "scheme-vibrant" }, { name: "Faithful", value: "scheme-content" }, { name: "Mono", value: "scheme-monochrome" }]
            onPicked: Wallpapers.recolor()
        }
        Row {
            leftPadding: 18; topPadding: 6; bottomPadding: 12; spacing: 8
            Repeater {
                model: [Theme.accent, Theme.selected, Theme.variant, Theme.dim, Theme.surface, Theme.critical]
                Rectangle { required property color modelData; width: 34; height: 34; radius: 17; color: modelData; Behavior on color { CAnim {} } }
            }
        }
    }
    Group {
        title: "Wallpaper"
        SetChoice {
            title: "Transition"; key: "wallEffect"
            options: [{ name: "Reveal", value: "reveal" }, { name: "Wave", value: "wave" }, { name: "Dissolve", value: "dissolve" }, { name: "Fade", value: "fade" }]
        }
        Grid {
            id: grid
            x: 14; topPadding: 8; bottomPadding: 8
            columns: 3; spacing: 12
            readonly property real cell: (root.width - 28 - 24) / 3
            Repeater {
                model: Wallpapers.files
                Item {
                    id: pic
                    required property string modelData
                    readonly property bool on: modelData === Wallpapers.current
                    width: grid.cell; height: width * 9 / 16
                    ClippingRectangle {
                        anchors.fill: parent
                        radius: 14; color: Theme.surface
                        Image { anchors.fill: parent; source: Wallpapers.url(pic.modelData); sourceSize: Qt.size(480, 270); fillMode: Image.PreserveAspectCrop; asynchronous: true }
                    }
                    Rectangle { anchors.fill: parent; radius: 14; color: "transparent"; border { width: pic.on ? 3 : 0; color: Theme.accent } }
                    StateLayer { radius: 14; onClicked: Wallpapers.apply(pic.modelData) }
                }
            }
        }
        SetRow { title: "Add wallpapers"; note: "Download some, or put images in Pictures/Wallpapers"
            Btn { icon: "travel_explore"; word: "Get more"; onClicked: { Shell.wallsPage = 1; Shell.walls = true; } }
            IconButton { icon: "refresh"; onClicked: Wallpapers.refresh() }
        }
    }
}
