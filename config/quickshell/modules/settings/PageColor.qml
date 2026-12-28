import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services

Column {
    id: root
    spacing: 18
    Component.onCompleted: Wallpapers.refresh()
    // our AI chat in Firefox's sidebar: on, old, off, or none without Firefox
    property string gemini: "none"
    readonly property string fox: Quickshell.shellPath("scripts/firefox.py")
    function setGemini(to) { if (!put.running) { put.command = ["python3", "-I", fox, "gemini", to]; put.running = true; } }
    Process { id: look; running: true; command: ["python3", "-I", root.fox, "state"]; stdout: StdioCollector { onStreamFinished: { try { root.gemini = JSON.parse(text).gemini; } catch (e) {} } } }
    Process { id: put; onExited: look.running = true }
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
        title: Wallpapers.fixed ? "Colors from wallpaper, instead of the theme above" : "Colors from wallpaper"
        StyleCards { width: parent.width }
        Row {
            visible: !Wallpapers.fixed
            leftPadding: 18; topPadding: 6; bottomPadding: 12; spacing: 8
            Repeater {
                model: [Theme.accent, Theme.selected, Theme.variant, Theme.dim, Theme.surface, Theme.critical]
                Rectangle { required property color modelData; width: 34; height: 34; radius: 17; color: modelData; Behavior on color { CAnim {} } }
            }
        }
    }
    Group {
        title: "Windows programs"
        SetToggle { title: "In the colors of the shell"; note: "Menus, buttons and file dialogs of Roblox Studio, Ararya Runner and Wine. Programs that run now get it at their next start"; key: "windowsLook" }
    }
    Group {
        title: "Firefox"
        SetToggle { title: "In the style of the shell"; note: "Round tabs and these colors. Start Firefox again to see it"; key: "firefox" }
        SetToggle { visible: Config.s.firefox; title: "Only browsing"; note: "No widgets, news, ads, VPN offers or usage reports. Sync, translation and the chatbot in the sidebar stay. Website names are looked up at Cloudflare, encrypted"; key: "firefoxClean" }
        SetRow {
            visible: root.gemini !== "none"
            title: "AI chat in the sidebar"
            note: root.gemini === "old" ? "There is a new version of it" : "Our own chat, instead of Firefox's chatbot. Reads the page you have open when you ask something. Needs a free API key for Google Gemini. Start Firefox again to see it, then press Alt+G"
            Row {
                spacing: 10
                Btn { visible: root.gemini === "old"; main: true; icon: "update"; word: "Update"; onClicked: root.setGemini("on") }
                Toggle { anchors.verticalCenter: parent.verticalCenter; on: root.gemini === "on" || root.gemini === "old"; onToggled: root.setGemini(on ? "off" : "on") }
            }
        }
    }
    Group {
        title: "Wallpaper"
        SetRow { title: "Style"; note: "Makes the wallpaper out of ASCII characters, Pac-Man, dots, bricks and more"
            Btn { icon: "grid_view"; word: "Choose"; onClicked: { Shell.wallsPage = 1; Shell.walls = true; } }
        }
        SetToggle { title: "Colors follow the wallpaper"; note: "Choosing a wallpaper also takes its colors. Off keeps your theme"; key: "wallColors" }
        SetToggle { title: "Moving wallpapers"; note: "Plays videos and GIFs without sound. Stands still behind a full screen and while locked"; key: "wallMotion" }
        SetToggle { visible: Config.s.wallMotion || Config.s.wallStyle !== ""; title: "Stand still on battery"; note: "Moving wallpapers and styles cost power"; key: "wallBattery" }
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
                        Image { anchors.fill: parent; source: Wallpapers.url(Wallpapers.small(pic.modelData)); sourceSize: Qt.size(480, 270); fillMode: Image.PreserveAspectCrop; asynchronous: true }
                    }
                    Rectangle { anchors.fill: parent; radius: 14; color: "transparent"; border { width: pic.on ? 3 : 0; color: Theme.accent } }
                    Rectangle { visible: Wallpapers.moves(pic.modelData); anchors { left: parent.left; top: parent.top; margins: 8 } width: 26; height: 26; radius: 13; color: Qt.alpha(Theme.base, 0.82); Icon { anchors.centerIn: parent; text: "play_arrow"; size: 17; color: Theme.text } }
                    StateLayer { radius: 14; onClicked: Wallpapers.choose(pic.modelData) }
                }
            }
        }
        SetRow { title: "Add wallpapers"; note: "Download some, or put pictures, videos or GIFs in Pictures/Wallpapers"
            Btn { icon: "travel_explore"; word: "Get more"; onClicked: { Shell.wallsPage = 2; Shell.walls = true; } }
            IconButton { icon: "refresh"; onClicked: Wallpapers.refresh() }
        }
    }
}
