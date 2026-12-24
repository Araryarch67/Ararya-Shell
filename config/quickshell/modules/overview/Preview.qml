import QtQuick
import Quickshell.Wayland

// Live picture of a window. Hyprland sometimes refuses a frame while a window changes, so it asks again.
ScreencopyView {
    id: root
    property var window: null
    property int tries: 0
    captureSource: window
    live: true
    onHasContentChanged: if (hasContent) tries = 0
    // no signal tells about a refused frame, so look whether one came
    Timer {
        interval: 220
        repeat: true
        running: !root.hasContent && !!root.window && root.tries < 12
        onTriggered: { root.tries++; root.captureSource = null; root.captureSource = Qt.binding(() => root.window); }
    }
}
