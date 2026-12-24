import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services

// The windows of this workspace, shown while Alt + Tab moves between them.
// Hyprland changes the focus itself; this only shows it and lets every click and key through.
Scope {
    id: root
    property bool open: false
    property real p: open ? 1 : 0
    Behavior on p { Anim { type: root.open ? Anim.Spatial : Anim.Effects; duration: (root.open ? 460 : 260) * Config.s.speed } }
    readonly property var special: Hyprland.activeToplevel?.workspace ?? Hyprland.focusedWorkspace
    // the same order as the shortcut in hyprland.lua: left to right, then top to bottom
    readonly property var tops: [...(special?.toplevels.values ?? [])].filter(t => t.lastIpcObject?.size).sort((a, b) => {
        const p = a.lastIpcObject.at, q = b.lastIpcObject.at;
        return p[0] - q[0] || p[1] - q[1] || (a.address < b.address ? -1 : 1);
    })
    readonly property int at: tops.findIndex(t => t === Hyprland.activeToplevel)
    Timer { id: wait; interval: 900; onTriggered: root.open = false }

    IpcHandler {
        target: "switcher"
        function flash(): void {
            Hyprland.refreshToplevels();
            soon.restart();
            wait.restart();
        }
    }
    // a moment for the new focus to be known
    Timer { id: soon; interval: 15; onTriggered: root.open = root.tops.length > 1 }

    LazyLoader {
        active: root.open || root.p > 0.001
        PanelWindow {
            id: win
            screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            mask: Region {}
            WlrLayershell.namespace: "ararya-switcher"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            Rectangle {
                id: panel
                readonly property int gap: 14
                // every window keeps its shape; the row shrinks when there are many
                readonly property var shape: root.tops.map(t => Math.max(0.6, Math.min(2.2, t.lastIpcObject.size[0] / Math.max(1, t.lastIpcObject.size[1]))))
                readonly property real sum: shape.reduce((a, b) => a + b, 0)
                readonly property real thumb: Math.min(170, (win.width * 0.8 - gap * (shape.length + 1)) / Math.max(0.1, sum))
                readonly property real full: sum * thumb + gap * (shape.length + 1)
                function spot(i) { return gap + shape.slice(0, i).reduce((a, b) => a + b * thumb + gap, 0); }
                anchors.centerIn: parent
                width: full * (0.55 + 0.45 * root.p)
                height: thumb + 62
                radius: 28
                color: Theme.base
                border { width: 1; color: Theme.line }
                opacity: Math.min(1, root.p * 1.5)
                scale: 0.8 + 0.2 * root.p
                clip: true
                layer.enabled: root.p < 0.97
                layer.effect: MultiEffect { blurEnabled: true; blurMax: 32; blur: Math.max(0, Math.min(1, 1 - root.p)) }

                Item {
                    x: (panel.width - panel.full) / 2
                    width: panel.full; height: parent.height
                    // the frame stretches towards the next window, then catches up
                    Rectangle {
                        id: mark
                        readonly property int i: Math.max(0, root.at)
                        property int last: 0
                        property bool forth: true
                        onIChanged: { forth = i > last; last = i; }
                        property real a: panel.spot(i) - 6
                        property real b: panel.spot(i) + (panel.shape[i] ?? 1) * panel.thumb + 6
                        Behavior on a { enabled: root.p > 0.2; Anim { type: Anim.Decel; duration: (mark.forth ? 420 : 200) * Config.s.speed } }
                        Behavior on b { enabled: root.p > 0.2; Anim { type: Anim.Decel; duration: (mark.forth ? 200 : 420) * Config.s.speed } }
                        x: a; width: Math.max(20, b - a)
                        y: panel.gap - 6; height: panel.thumb + 12
                        radius: 20
                        color: Theme.selected
                        border { width: 2; color: Theme.accent }
                    }
                    Repeater {
                        model: ScriptModel { values: root.tops }
                        Item {
                            id: item
                            required property var modelData
                            required property int index
                            readonly property bool on: index === root.at
                            readonly property var entry: DesktopEntries.heuristicLookup(modelData.lastIpcObject?.class ?? "")
                            Enter { of: item; order: item.index; dy: 40; zoom: 0.8; tilt: -30; fade: false }
                            x: panel.spot(index); y: panel.gap
                            width: (panel.shape[index] ?? 1) * panel.thumb; height: panel.thumb
                            ClippingRectangle {
                                anchors.fill: parent
                                radius: 15
                                color: Theme.surface
                                scale: item.on ? 1 : 0.93
                                opacity: item.on ? 1 : 0.6
                                Behavior on scale { Anim { type: Anim.FastSpatial } }
                                Behavior on opacity { Anim { type: Anim.Effects } }
                                IconImage { anchors.centerIn: parent; visible: !view.hasContent; implicitSize: 48; source: badge.source }
                                Preview { id: view; anchors.fill: parent; window: item.modelData.wayland }
                            }
                            Row {
                                y: parent.height + 16
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 7
                                IconImage { id: badge; anchors.verticalCenter: parent.verticalCenter; implicitSize: 18; source: Quickshell.iconPath(item.entry?.icon ?? "", "application-x-executable") }
                                Label {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.min(implicitWidth, item.width - 30); elide: Text.ElideRight
                                    text: item.entry?.name || item.modelData.lastIpcObject?.class || item.modelData.title
                                    color: item.on ? Theme.accent : Theme.variant
                                    bold: item.on
                                    font.pixelSize: Theme.px(12)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
