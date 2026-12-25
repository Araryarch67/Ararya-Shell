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
    readonly property bool seen: Config.s.viz && !Config.saving && !full && !Shell.placing

    visible: Config.s.viz && !Config.saving && !Shell.placing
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
            if (["openwindow", "movewindowv2", "changefloatingmode", "fullscreen", "workspacev2"].includes(ev.name)) Hyprland.refreshToplevels();
        }
    }
    Loader { anchors.fill: parent; active: win.seen; sourceComponent: VizView {} }
}
