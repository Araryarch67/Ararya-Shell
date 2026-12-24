pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Setelan pengguna, disimpan di settings.json. Diubah lewat Ararya Shell Settings.
Singleton {
    id: root
    property alias s: adapter
    readonly property var defaults: ({
        font: "Space Grotesk", fontScale: 1, radius: 25, frame: 10, speed: 1,
        workspaces: 5, pacman: true, showTitle: true, showTray: true, clockIcon: true,
        peek: true, osd: true, toasts: true, eqOn: false, eq: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0], scheme: "scheme-tonal-spot", wallEffect: "reveal", palette: "wallpaper",
        termFont: "Iosevka Nerd Font", termSize: 12, termOpacity: 1,
        viz: true, vizStyle: "bars", vizBars: 48, vizMirror: true, vizW: 0.46, vizH: 0.16, vizX: 0.52, vizY: 0.94
    })
    function reset() { for (const k in defaults) adapter[k] = defaults[k]; }

    FileView {
        id: file
        path: Quickshell.shellPath("settings.json")
        blockLoading: true
        printErrors: false
        onAdapterUpdated: save.restart()
        JsonAdapter {
            id: adapter
            property string font: "Space Grotesk"
            property real fontScale: 1
            property int radius: 25
            property int frame: 10
            property real speed: 1
            property int workspaces: 5
            property bool pacman: true
            property bool showTitle: true
            property bool showTray: true
            property bool clockIcon: true
            property bool peek: true
            property bool osd: true
            property bool toasts: true
            property bool eqOn: false
            property list<real> eq: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
            property var displayModes: ({})      // monitor: mode
            property var displaySaved: ({})      // monitor: resolution, scale, rotation, position
            property var binds: ({})             // original keys: new keys, or false
            property var hypr: ({})              // Hyprland settings, see services/Hypr.qml
            property string scheme: "scheme-tonal-spot"
            property string palette: "wallpaper"  // or the id of a theme in palettes.json
            property string wallEffect: "reveal"  // reveal, wave, dissolve, fade
            property string termFont: "Iosevka Nerd Font"
            property real termSize: 12
            property real termOpacity: 1
            property bool viz: true              // desktop visualizer
            property string vizStyle: "bars"
            property int vizBars: 48
            property bool vizMirror: true
            property real vizW: 0.46             // size and place, as fractions of the screen
            property real vizH: 0.16
            property real vizX: 0.52
            property real vizY: 0.94
        }
    }
    Timer { id: save; interval: 300; onTriggered: file.writeAdapter() }

    // setelan terminal ditulis ke berkas yang di-include kitty.conf
    readonly property string kitty: `# Dibuat oleh Ararya Shell Settings\nfont_family ${adapter.termFont}\nfont_size ${adapter.termSize.toFixed(1)}\nbackground_opacity ${adapter.termOpacity.toFixed(2)}\n`
    property bool ready: false
    Component.onCompleted: ready = true
    onKittyChanged: if (ready) term.restart()
    Timer {
        id: term
        interval: 400
        onTriggered: Quickshell.execDetached(["sh", "-c", 'printf %s "$1" > "$HOME/.config/kitty/ararya.conf" && pkill -USR1 -x kitty', "sh", root.kitty])
    }
}
