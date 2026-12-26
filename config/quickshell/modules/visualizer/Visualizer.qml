import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.config
import qs.services

// The visualizer on the desktop, above the wallpaper and behind every window. It keeps going while apps are open:
// it shows between them, around floating ones and through transparent ones. Only a full screen stops it.
// Clicks pass through it.
PanelWindow {
    id: win
    readonly property real sw: screen?.width ?? 1
    readonly property real sh: screen?.height ?? 1
    readonly property var windows: Hyprland.monitorFor(screen)?.activeWorkspace?.toplevels.values ?? []
    readonly property bool full: windows.some(w => w.lastIpcObject?.fullscreen > 1)
    // Windows lie over most of it: then it rests, or the graphics card draws 60 pictures a second behind them. See-through terminals do not count
    readonly property bool covered: {
        const m = Hyprland.monitorFor(screen); if (!m) return false;
        const over = windows.map(w => w.lastIpcObject).filter(o => o?.at && o.size && !(Config.s.termOpacity < 1 && /kitty|foot|alacritty|ghostty|wezterm/i.test(o.class ?? "")));
        const left = m.x + margins.left, top = m.y + margins.top; let hid = 0;
        for (let i = 0; i < 40; i++) for (let j = 0; j < 5; j++) {
            const x = left + implicitWidth * (i + 0.5) / 40, y = top + implicitHeight * (j + 0.5) / 5;
            if (over.some(o => x >= o.at[0] && x < o.at[0] + o.size[0] && y >= o.at[1] && y < o.at[1] + o.size[1])) hid++;
        }
        return hid >= 130;
    }
    readonly property bool seen: Config.s.viz && !Config.saving && !full && !covered && !Shell.placing

    // without sound there is no window either: an empty one still holds pictures of its own size
    readonly property bool wanted: seen && (!Spectrum.silent || Spectrum.demo)
    property bool awake: false
    onWantedChanged: if (wanted) { rest.stop(); awake = true; } else rest.restart()
    Timer { id: rest; interval: 3000; onTriggered: win.awake = false }
    visible: awake && Config.s.viz && !Config.saving && !Shell.placing
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "ararya-visualizer"
    WlrLayershell.layer: WlrLayer.Bottom
    mask: Region {}
    implicitWidth: Math.round(sw * Config.s.vizW)
    implicitHeight: Math.round(sh * Config.s.vizH)
    anchors { top: true; left: true }
    margins { left: Math.round((sw - implicitWidth) * Config.s.vizX); top: Math.round((sh - implicitHeight) * Config.s.vizY) }

    property bool counted: false
    function count(on) { if (on !== counted) { counted = on; Spectrum.viewers += on ? 1 : -1; } }
    onSeenChanged: count(seen)
    Component.onCompleted: count(seen)
    Component.onDestruction: count(false)

    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            if (["openwindow", "closewindow", "activewindowv2", "movewindowv2", "changefloatingmode", "fullscreen", "workspacev2"].includes(ev.name)) Hyprland.refreshToplevels();
        }
    }
    Loader { anchors.fill: parent; active: win.seen; sourceComponent: VizView {} }
}
