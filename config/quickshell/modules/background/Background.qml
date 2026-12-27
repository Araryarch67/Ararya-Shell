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
        if (glancing) { if (!dash.running) swap(); return; }       // it is on screen already, in small; its transition needs the old one until the end
        blend.t = 0;
        run.restart();
    }

    function swap() {
        const old = shown;
        shown = other;
        old.path = "";
        Qt.callLater(load);      // in here the animation still counts as running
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
    // all of it in one item, so a style can be laid over the picture, the film and the transition
    Item {
        id: scene
        readonly property string style: WallStyles.ids.includes(Config.s.wallStyle) ? Config.s.wallStyle : ""
        anchors.fill: parent
        layer { enabled: style !== ""; smooth: true; textureSize: WallStyles.layerSize(style, Config.s.wallCell, width, height); effect: StyledLayer { awake: !Wallpapers.held && !win.full && !(Config.s.wallBattery && !Sys.plugged) } }
    }
    Wall { id: a; parent: scene }
    Wall { id: b; parent: scene }
    ShaderEffect {
        id: blend
        parent: scene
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
        onFinished: win.swap()
    }

    // the film of a moving wallpaper, over its still picture
    readonly property var screenNow: Hyprland.monitorFor(screen)
    readonly property bool full: screenNow?.activeWorkspace?.toplevels.values.some(w => w.lastIpcObject?.fullscreen > 1) ?? false
    // what is known about the windows is as old as the last question, so ask again when it can have changed
    Connections {
        target: Hyprland
        enabled: scene.style !== "" || Wallpapers.moves(win.current)
        function onRawEvent(ev) { if (["fullscreen", "openwindow", "closewindow", "movewindowv2", "workspacev2"].includes(ev.name)) ask.restart(); }
    }
    Timer { id: ask; interval: 150; onTriggered: Hyprland.refreshToplevels() }
    readonly property string film: Wallpapers.lively(current) && !Config.calm && Wallpapers.moves(current) && still !== "" && shown.path === still && !run.running ? current : ""
    Loader {
        id: reel
        parent: scene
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

    // Going through the list: the small copy of what is in the middle, at once. It leaves when the sharp one hangs behind it.
    readonly property string glance: Wallpapers.glance
    readonly property bool glancing: glance !== ""
    readonly property bool hung: glancing && glance === current && shown.path === still && shown.status === Image.Ready && !run.running
    property Glance top: g1
    property Item under: a          // what it moves in over
    property bool small: false      // a small copy is on screen
    onGlanceChanged: if (glance !== "") { if (dash.running) dash.complete(); (top === g1 ? g2 : g1).show(Wallpapers.small(glance)); }
    onHungChanged: if (hung) leave.restart()
    Timer { id: leave; interval: 160; onTriggered: if (dash.running) restart(); else if (win.hung) { fade.restart(); Wallpapers.glance = ""; } }
    function arrive(next) {
        fade.stop(); quick.opacity = 1; g1.opacity = 1; g2.opacity = 1;
        under = small ? top : shown;
        top = next; small = true; quick.t = 0;
        dash.restart();
    }
    component Glance: Image {
        id: copy
        property string path: ""
        readonly property vector2d crop: {
            const image = implicitWidth / Math.max(1, implicitHeight), screen = win.width / Math.max(1, win.height);
            return image > screen ? Qt.vector2d(screen / image, 1) : Qt.vector2d(1, image / screen);
        }
        function show(p) { if (path === p && status === Image.Ready) win.arrive(copy); else path = p; }
        anchors.fill: parent
        source: Wallpapers.url(path)
        sourceSize.width: 1280
        fillMode: Image.PreserveAspectCrop
        asynchronous: true; cache: false
        visible: win.small && win.top === copy && !dash.running
        onStatusChanged: if (status === Image.Ready && win.top !== copy && win.glancing) win.arrive(copy)
    }
    Glance { id: g1; parent: scene }
    Glance { id: g2; parent: scene }
    NumberAnimation { id: fade; target: win.top; property: "opacity"; to: 0; duration: 220; onFinished: { win.small = false; g1.path = ""; g2.path = ""; } }
    ShaderEffect {
        id: quick
        parent: scene
        property real t: 0
        property real style: blend.style
        property real aspect: blend.aspect
        property vector2d cropA: win.under.crop
        property vector2d cropB: win.top.crop
        property vector2d origin: blend.origin
        property var before: win.under
        property var after: win.top
        anchors.fill: parent
        visible: dash.running
        fragmentShader: "transition.frag.qsb"
    }
    // the same transition, but short: the next one can come at any moment
    NumberAnimation {
        id: dash
        target: quick; property: "t"
        from: 0; to: 1
        duration: (blend.style === 3 ? 350 : 700) * Math.max(0.3, Config.fade)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.3, 0, 0.2, 1, 1, 1]
        onFinished: Qt.callLater(win.begin)
    }
}
