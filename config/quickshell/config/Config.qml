pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Setelan pengguna, disimpan di settings.json. Diubah lewat Ararya Shell Settings.
Singleton {
    id: root
    property alias s: adapter
    property bool saving: false       // set by services/Saver.qml
    readonly property bool calm: adapter.calm
    readonly property real fade: adapter.speed * (saving ? 0.7 : 1)      // colors and opacity
    readonly property real speed: calm ? 0 : fade                        // everything that moves
    readonly property var defaults: ({
        font: "Space Grotesk", fontScale: 1, radius: 25, frame: 10, speed: 1, calm: false,
        bar: "left", workspaces: 5, pacman: true, showTitle: true, showTray: true, trayPins: [], clockIcon: true, clock12: false,
        peek: true, peekQuick: true, peekSide: true, sideKeys: true, peekBar: true, lyrics: false, osd: true, toasts: true, dnd: 0, eqOn: false, eq: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0], scheme: "scheme-tonal-spot", wallEffect: "reveal", wallMotion: true, wallStyle: "", wallCell: 14, wallInk: "picture", wallMove: "twinkle", wallPace: 1, wallBattery: true, palette: "wallpaper",
        termFont: "Iosevka Nerd Font", termSize: 12, termOpacity: 1,
        boost: false, idleLock: 10, idleScreen: 0, idleSleep: 0, idleSleepAc: 0, clip: true, recSound: "system", updCheck: true, devEditor: "", saver: "battery", usb: "ask", backupAuto: true, nightAuto: false, nightFrom: 18.5, nightTo: 6, nightTemp: 4000,
        viz: true, vizStyle: "bars", vizBars: 48, vizMirror: true, vizGlow: 0.6, vizPeaks: true, vizReflect: false, vizW: 0.46, vizH: 0.16, vizX: 0.52, vizY: 0.94
    })
    // a copy of every setting, to keep or to take to another computer. Only what this version knows is taken back, and never a command
    function copy() { const o = {}; for (const k in defaults) o[k] = adapter[k]; return JSON.stringify(o, null, 2); }
    function take(text) {
        let o; try { o = JSON.parse(text); } catch (e) { return false; }
        if (!o || typeof o !== "object" || Array.isArray(o)) return false;
        const good = Object.keys(defaults).filter(k => k !== "devEditor" && k in o && o[k] !== null && typeof o[k] === typeof defaults[k] && Array.isArray(o[k]) === Array.isArray(defaults[k]));
        for (const k of good) adapter[k] = o[k];
        return good.length > 0;
    }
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
            property bool calm: false            // reduce motion: fade instead of moving
            property int workspaces: 5
            property string bar: "left"          // left, bottom, right, top
            property bool pacman: true
            property bool showTitle: true
            property bool showTray: true
            property list<string> trayPins: []   // the ones that stay in the bar
            property bool clockIcon: true
            property bool clock12: false
            property bool peek: true
            property bool peekQuick: true
            property bool peekSide: true
            property bool peekBar: true
            property bool sideKeys: true         // power, sound and light beside the notifications
            property bool lyrics: false          // asks LRCLIB and Better Lyrics, with title and artist
            property bool osd: true
            property bool toasts: true
            property real dnd: 0                 // do not disturb: 0 off, -1 on, or when it ends
            property bool eqOn: false
            property list<real> eq: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
            property var displayModes: ({})      // monitor: mode
            property var displayPlaces: ({})     // set of monitors: { monitor: "XxY" }
            property var displaySaved: ({})      // monitor: resolution, scale, rotation, position
            property var binds: ({})             // original keys: new keys, or false
            property var hypr: ({})              // Hyprland settings, see services/Hypr.qml
            property string scheme: "scheme-tonal-spot"
            property string palette: "wallpaper"  // or the id of a theme in palettes.json
            property bool wallMotion: true        // moving wallpapers move
            property list<string> wallPins: []    // these come first
            property list<string> wallStill: []   // moving ones that you want to stand still
            property string wallStyle: ""         // characters, arcade, dots, ... or nothing: modules/background/WallStyles.qml
            property int wallCell: 14             // how high one of them is
            property string wallInk: "picture"    // colors of the picture, of the theme, or one
            property string wallMove: "twinkle"   // how a style moves: none, twinkle, rain, wave
            property real wallPace: 1             // and how fast
            property bool wallBattery: true       // but stand still on battery
            property bool wallColors: true        // choosing a wallpaper also takes its colors, instead of the fixed theme
            property string wallEffect: "reveal"  // reveal, wave, dissolve, fade
            property string termFont: "Iosevka Nerd Font"
            property real termSize: 12
            property real termOpacity: 1
            property bool clip: true              // keep a clipboard history
            property bool pickGrid: true          // the file chooser: pictures or rows
            property bool pickHidden: false
            property string pickSort: "name"      // name, date, size
            property list<string> emoji: []       // the last ones you used
            property string recSound: "system"    // system, mic, none
            property bool boost: false            // volume up to 150%
            property real idleLock: 10            // minutes without anyone, 0 is never
            property real idleScreen: 0
            property real idleSleep: 0            // on battery
            property real idleSleepAc: 0
            property bool updCheck: true
            property string devEditor: ""
            property string version: ""           // the last version you have seen
            property string saver: "battery"      // use less power: battery, low, always, never
            property string usb: "ask"             // a drive is plugged in: ask, open, quiet
            property bool backupAuto: true        // every day, when the disk is there
            property bool phone: false            // KDE Connect listens on the network
            property bool nightAuto: false        // warm colors between two hours
            property real nightFrom: 18.5
            property real nightTo: 6
            property int nightTemp: 4000
            property bool welcome: false          // set by the installer: greet once
            property bool viz: true              // desktop visualizer
            property string vizStyle: "bars"
            property int vizBars: 48
            property bool windowsLook: true      // our colors in Windows programs, scripts/winlook.py
            property bool firefox: false         // our look in Firefox, scripts/firefox.py
            property bool firefoxClean: false    // and without what is not browsing
            property bool vizMirror: true
            property real vizGlow: 0.6
            property bool vizPeaks: true
            property bool vizReflect: false
            property real vizW: 0.46             // size and place, as fractions of the screen
            property real vizH: 0.16
            property real vizX: 0.52
            property real vizY: 0.94
        }
    }
    Timer { id: save; interval: 300; onTriggered: file.writeAdapter() }

    // setelan terminal ditulis ke berkas yang di-include kitty.conf
    readonly property string kitty: `# Written by Ararya Shell Settings\nfont_family ${adapter.termFont}\nfont_size ${adapter.termSize.toFixed(1)}\nbackground_opacity ${adapter.termOpacity.toFixed(2)}\n`
    property bool ready: false
    Component.onCompleted: ready = true
    onKittyChanged: if (ready && !Quickshell.env("ARARYA_INSTALLER")) term.restart()
    Timer {
        id: term
        interval: 400
        onTriggered: Quickshell.execDetached(["sh", "-c", 'mkdir -p "$HOME/.config/kitty"; printf %s "$1" > "$HOME/.config/kitty/ararya.conf" && pkill -USR1 -x kitty', "sh", root.kitty])
    }
}
