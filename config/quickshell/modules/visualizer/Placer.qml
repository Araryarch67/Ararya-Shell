import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.config
import qs.components
import qs.services

// Move and resize the visualizer by hand: drag the box, or its corner
PanelWindow {
    id: win
    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: Qt.alpha(Theme.base, 0.55)
    WlrLayershell.namespace: "ararya-placer"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    Component.onCompleted: Spectrum.viewers++
    Component.onDestruction: Spectrum.viewers--

    function clamp(v, a, b) { return Math.max(a, Math.min(b, v)); }
    function save() {
        Config.s.vizW = Number((box.width / win.width).toFixed(4));
        Config.s.vizH = Number((box.height / win.height).toFixed(4));
        Config.s.vizX = win.width - box.width < 1 ? 0.5 : Number((box.x / (win.width - box.width)).toFixed(4));
        Config.s.vizY = win.height - box.height < 1 ? 0.5 : Number((box.y / (win.height - box.height)).toFixed(4));
    }

    Item {
        anchors.fill: parent
        focus: true
        Keys.onPressed: ev => { if ([Qt.Key_Escape, Qt.Key_Return, Qt.Key_Enter].includes(ev.key)) Shell.placing = false; }

        Rectangle {
            id: box
            width: win.width * Config.s.vizW; height: win.height * Config.s.vizH
            x: (win.width - width) * Config.s.vizX; y: (win.height - height) * Config.s.vizY
            color: Qt.alpha(Theme.text, 0.05)
            radius: 16
            border { width: 1.5; color: Qt.alpha(Theme.accent, 0.7) }
            VizView { anchors { fill: parent; margins: 6 } }
            MouseArea {
                anchors.fill: parent
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                drag { target: box; threshold: 0; minimumX: 0; minimumY: 0; maximumX: win.width - box.width; maximumY: win.height - box.height }
                onReleased: win.save()
            }
            Rectangle {
                anchors { horizontalCenter: parent.right; verticalCenter: parent.bottom }
                width: 18; height: 18; radius: 9
                color: Theme.accent
                MouseArea {
                    property point from
                    property size was
                    anchors { fill: parent; margins: -10 }
                    cursorShape: Qt.SizeFDiagCursor
                    onPressed: ev => { from = mapToItem(null, ev.x, ev.y); was = Qt.size(box.width, box.height); }
                    onPositionChanged: ev => {
                        const p = mapToItem(null, ev.x, ev.y);
                        box.width = win.clamp(was.width + p.x - from.x, 160, win.width - box.x);
                        box.height = win.clamp(was.height + p.y - from.y, 60, win.height - box.y);
                    }
                    onReleased: win.save()
                }
            }
        }
        Rectangle {
            anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 48 }
            width: bar.implicitWidth + 28; height: 56; radius: 28
            color: Theme.base
            Row {
                id: bar
                anchors.centerIn: parent
                spacing: 18
                Label { anchors.verticalCenter: parent.verticalCenter; leftPadding: 8; text: "Drag to move, pull the corner to resize"; color: Theme.variant }
                Rectangle {
                    width: word.implicitWidth + 36; height: 36; radius: 18; color: Theme.accent
                    Label { id: word; anchors.centerIn: parent; text: "Done"; bold: true; color: Theme.accentText }
                    StateLayer { tint: Theme.accentText; onClicked: Shell.placing = false }
                }
            }
        }
    }
}
