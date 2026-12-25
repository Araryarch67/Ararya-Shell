import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import Quickshell.Hyprland

// Draws the wallpaper. A shader blends the old one into the new one, and is off the rest of the time.
PanelWindow {
    id: win
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "#14161e"
    WlrLayershell.namespace: "quickshell-background"
    WlrLayershell.layer: WlrLayer.Background

    property Wall shown: a           // what is on screen, or leaving it
    readonly property Wall other: shown === a ? b : a
    readonly property string current: Wallpapers.current
    readonly property string still: Wallpapers.picture(current)
    onStillChanged: load()
    Component.onCompleted: { a.path = still; }

    // a new choice during a transition waits for its end
    function load() {
        if (run.running || still === "") return;
        if (shown.path === "" || shown.status === Image.Error) shown.path = still;
        else other.path = shown.path === still ? "" : still;
        begin();
    }
    function begin() {
        if (run.running || other.path === "" || other.status !== Image.Ready) return;
        blend.t = 0;
        run.restart();
    }

    component Wall: Image {
        property string path: ""
        // part of the image that fills the screen
        readonly property vector2d crop: {
            const image = implicitWidth / Math.max(1, implicitHeight), screen = win.width / Math.max(1, win.height);
            return image > screen ? Qt.vector2d(screen / image, 1) : Qt.vector2d(1, image / screen);
        }
        anchors.fill: parent
        source: Wallpapers.url(path)
        sourceSize: Qt.size(win.width * win.devicePixelRatio, win.height * win.devicePixelRatio)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        visible: win.shown === this && !run.running
        onStatusChanged: if (status === Image.Ready && win.other === this) win.begin()
    }
    Wall { id: a }
    Wall { id: b }
    ShaderEffect {
        id: blend
        property real t: 0
        property real style: Config.calm ? 3 : ["reveal", "wave", "dissolve", "fade"].indexOf(Config.s.wallEffect)
        property real aspect: width / Math.max(1, height)
        property vector2d cropA: win.shown.crop
        property vector2d cropB: win.other.crop
        property vector2d origin: Qt.vector2d(0.5, 1)      // where the launcher is
        property var before: win.shown
        property var after: win.other
        anchors.fill: parent
        visible: run.running
        fragmentShader: "transition.frag.qsb"
    }
    NumberAnimation {
        id: run
        target: blend; property: "t"
        from: 0; to: 1
        duration: (blend.style === 3 ? 800 : 1400) * Math.max(0.3, Config.fade)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.4, 0, 0.3, 1, 1, 1]
        onFinished: {
            const old = win.shown;
            win.shown = win.other;
            old.path = "";
            Qt.callLater(win.load);      // in here the animation still counts as running
        }
    }

    // the film of a moving wallpaper, over its still picture
    readonly property var screenNow: Hyprland.monitorFor(screen)
    readonly property bool full: screenNow?.activeWorkspace?.toplevels.values.some(w => w.lastIpcObject?.fullscreen > 1) ?? false
    readonly property string film: Config.s.wallMotion && !Config.calm && Wallpapers.moves(current) && still !== "" && shown.path === still && !run.running ? current : ""
    Loader {
        id: reel
        property string file: ""
        anchors.fill: parent
        active: file !== "" && (win.film === file || opacity > 0)
        opacity: win.film === file && file !== "" && item?.begun ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 350 } }
        onActiveChanged: if (!active) Qt.callLater(win.roll)
        sourceComponent: Film {
            source: Wallpapers.url(reel.file)
            hold: Wallpapers.held || win.full || Config.s.wallBattery && !Sys.plugged
            onFailed: why => { console.warn("moving wallpaper:", why); win.broken = reel.file; reel.file = ""; }
        }
    }
    property string broken: ""
    onFilmChanged: roll()
    function roll() { if (film !== "" && film !== broken && !reel.active) reel.file = film; else if (film === "" && !reel.active) reel.file = ""; }
}
