import QtQuick
import QtQuick.Window
import Quickshell
import qs.config

// Draws what is under it out of characters, dots, bricks, ... For layer.effect, which gives it "source".
// The layer has to be layerSize(...) big: 4 x 4 pixels for a cell. It only works when the picture changes or moves, so a still one costs nothing.
ShaderEffect {
    id: root
    property var source
    property string kind: Config.s.wallStyle
    property real unit: Config.s.wallCell            // height of a cell
    property string paint: Config.s.wallInk
    property bool awake: true                        // may move now
    readonly property real motion: Config.calm ? 0 : Math.max(0, WallStyles.motions.indexOf(Config.s.wallMove))
    property real clock: 0
    // 20 pictures a second are enough for characters, and cost far less than what the screen can do
    Timer { running: root.awake && root.motion > 0; repeat: true; interval: 50; onTriggered: root.clock = (root.clock + 0.05 * Config.s.wallPace) % 3600 }
    readonly property real look: Math.max(0, WallStyles.ids.indexOf(kind))
    readonly property real ink: ["picture", "theme", "mono"].indexOf(paint)
    readonly property vector2d grid: WallStyles.grid(kind, unit, width, height)
    readonly property vector2d cell: Qt.vector2d(width * Screen.devicePixelRatio / Math.max(1, grid.x), height * Screen.devicePixelRatio / Math.max(1, grid.y))
    readonly property color dark: Theme.base
    readonly property color accent: Theme.accent
    readonly property color light: Theme.text
    // from dark to light. A list, because the engine cuts signs beyond U+FFFF in two
    readonly property var signs: kind === "arcade" ? [" ", "\u00b7", "\u2022", "\u25cf", String.fromCodePoint(0xF0BAF), String.fromCodePoint(0xF02A0)] : " .:-=+*coaXO#%8@".split("")
    readonly property real count: signs.length
    property var atlas: sheet
    fragmentShader: "file://" + Quickshell.shellPath("modules/background/style.frag.qsb") + "?2"      // it is made in other files, a relative name would look there. Count up after a change: a running shell keeps the old one under the old name

    // every sign once, beside each other
    Row {
        id: row
        visible: false
        Repeater {
            model: root.signs.concat(["|", "/", "-", "\\"])
            Text {
                required property string modelData
                width: Math.ceil(root.cell.x); height: Math.ceil(root.cell.y)
                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                text: modelData; color: "white"; textFormat: Text.PlainText
                font { family: "Iosevka Nerd Font"; pixelSize: Math.max(4, Math.round(root.cell.y * (root.kind === "arcade" ? 0.86 : 0.92))); weight: Font.Bold }
            }
        }
    }
    ShaderEffectSource { id: sheet; sourceItem: row; textureSize: Qt.size(Math.max(1, row.width), Math.max(1, row.height)); visible: false; smooth: true }
}
