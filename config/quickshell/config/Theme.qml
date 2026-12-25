pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Warna dari colors.json buatan matugen. Nilai di JsonAdapter adalah cadangan.
Singleton {
    id: root
    // warna
    property color base: c.barBg        // bingkai, bar, dan panel
    property color line: c.hover        // garis tipis
    property color surface: c.surface
    property color card: c.container       // kartu di dalam panel
    property color variant: c.textVariant  // teks sekunder
    property color selected: c.secondaryContainer
    property color selectedText: c.secondaryContainerText
    property color text: c.text
    property color dim: c.dim
    property color accent: c.accent
    property color accentText: c.accentText
    property color accent2: c.accent2
    property color critical: c.critical

    // new colors glide in together with the new wallpaper
    property bool ready: false
    Timer { running: true; interval: 800; onTriggered: root.ready = true }
    component Glide: ColorAnimation { duration: 500 * Config.fade; easing.type: Easing.InOutCubic }
    Behavior on base { enabled: root.ready; Glide {} }
    Behavior on line { enabled: root.ready; Glide {} }
    Behavior on surface { enabled: root.ready; Glide {} }
    Behavior on card { enabled: root.ready; Glide {} }
    Behavior on variant { enabled: root.ready; Glide {} }
    Behavior on selected { enabled: root.ready; Glide {} }
    Behavior on selectedText { enabled: root.ready; Glide {} }
    Behavior on text { enabled: root.ready; Glide {} }
    Behavior on dim { enabled: root.ready; Glide {} }
    Behavior on accent { enabled: root.ready; Glide {} }
    Behavior on accentText { enabled: root.ready; Glide {} }
    Behavior on accent2 { enabled: root.ready; Glide {} }
    Behavior on critical { enabled: root.ready; Glide {} }

    // huruf
    readonly property string textFont: Config.s.font
    function px(n) { return Math.round(n * Config.s.fontScale); }
    readonly property string symbolFont: "Material Symbols Rounded"
    readonly property string iconFont: "JetBrainsMono Nerd Font"

    // ukuran
    readonly property int barInner: 40
    readonly property int barWidth: 60
    readonly property string bar: ["bottom", "right", "top"].includes(Config.s.bar) ? Config.s.bar : "left"      // the side it is on
    readonly property bool flat: bar === "top" || bar === "bottom"
    readonly property int upright: flat ? 90 : 0
    // how far the bar or the frame reaches in from each side
    readonly property int edgeL: bar === "left" ? barWidth : frame
    readonly property int edgeR: bar === "right" ? barWidth : frame
    readonly property int edgeT: bar === "top" ? barWidth : frame
    readonly property int edgeB: bar === "bottom" ? barWidth : frame
    readonly property int frame: Config.s.frame
    readonly property int radius: Config.s.radius      // sudut bingkai dan panel
    readonly property int radiusSmall: 6
    readonly property int padding: 16

    // font dimuat dari berkasnya, supaya aktif tanpa memulai ulang Quickshell
    FontLoader { source: "file:///usr/share/fonts/TTF/MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf" }
    FontLoader { source: `file://${Quickshell.env("HOME")}/.local/share/fonts/SpaceGrotesk[wght].ttf` }
    FontLoader { source: "file:///usr/share/fonts/TTF/IosevkaNerdFont-Regular.ttf" }
    FontLoader { source: "file:///usr/share/fonts/TTF/IosevkaNerdFont-Medium.ttf" }
    FontLoader { source: "file:///usr/share/fonts/TTF/IosevkaNerdFont-Bold.ttf" }

    FileView {
        path: Quickshell.shellPath("colors.json")
        watchChanges: true
        printErrors: false
        blockLoading: true
        onFileChanged: reload()
        JsonAdapter {
            id: c
            property string barBg: "#0c0d10"
            property string surface: "#232735"
            property string hover: "#2f3446"
            property string text: "#dce1f0"
            property string dim: "#8a90a6"
            property string accent: "#33ccff"
            property string accentText: "#14161e"
            property string accent2: "#cec0e8"
            property string critical: "#ff5f5f"
            property string container: "#1a1d26"
            property string textVariant: "#b8bdd0"
            property string secondaryContainer: "#2c3a4a"
            property string secondaryContainerText: "#d5e4f7"
        }
    }
}
