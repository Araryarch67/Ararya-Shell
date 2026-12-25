import QtQuick
import Quickshell.Widgets
import qs.config
import qs.services
import qs.modules.overview

// A workspace in small: the wallpaper with live pictures of its windows
Item {
    id: root
    property var ws: null
    readonly property var mon: ws?.monitor ?? null
    readonly property bool turned: (mon?.lastIpcObject?.transform ?? 0) % 2 === 1
    readonly property real monW: ((turned ? mon?.height : mon?.width) ?? 1600) / (mon?.scale || 1)
    readonly property real monH: ((turned ? mon?.width : mon?.height) ?? 1000) / (mon?.scale || 1)
    readonly property real k: Math.max(width / monW, height / monH)
    Image { anchors.fill: parent; source: Wallpapers.url(Wallpapers.picture(Wallpapers.current)); sourceSize: Qt.size(1280, 800); fillMode: Image.PreserveAspectCrop; asynchronous: true }
    Repeater {
        model: (root.ws?.toplevels.values ?? []).filter(t => t.lastIpcObject?.size)
        ClippingRectangle {
            id: box
            required property var modelData
            readonly property var info: modelData.lastIpcObject
            x: (info.at[0] - (root.mon?.x ?? 0)) * root.k; y: (info.at[1] - (root.mon?.y ?? 0)) * root.k
            width: info.size[0] * root.k; height: info.size[1] * root.k
            z: (info.fullscreen ? 500 : info.floating ? 300 : 100) - (info.focusHistoryID ?? 0)
            radius: 6
            color: Theme.surface
            Preview { anchors.fill: parent; window: box.modelData.wayland }
        }
    }
}
