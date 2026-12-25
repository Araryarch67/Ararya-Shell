import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.config
import qs.services

// The visualizer on the desktop. With an app open it moves in front of it, see-through; never over a full screen.
// Clicks pass through it.
PanelWindow {
    id: win
    readonly property real sw: screen?.width ?? 1
    readonly property real sh: screen?.height ?? 1
    readonly property var windows: Hyprland.monitorFor(screen)?.activeWorkspace?.toplevels.values ?? []
    readonly property bool full: windows.some(w => w.lastIpcObject?.fullscreen > 1)
    readonly property bool over: Config.s.vizOver && windows.length > 0 && !full
    readonly property bool covered: full || !over && windows.some(w => !w.lastIpcObject?.floating || w.lastIpcObject.fullscreen > 0)
    readonly property bool seen: Config.s.viz && !Config.saving && !covered && !Shell.placing

    visible: Config.s.viz && !Config.saving && !Shell.placing
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "ararya-visualizer"
    WlrLayershell.layer: over && Shell.open === "" ? WlrLayer.Top : WlrLayer.Bottom     // menus of the shell stay in front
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
    Loader { anchors.fill: parent; active: win.seen; opacity: win.over ? Config.s.vizFade : 1; Behavior on opacity { NumberAnimation { duration: 400 } } sourceComponent: VizView {} }
}
