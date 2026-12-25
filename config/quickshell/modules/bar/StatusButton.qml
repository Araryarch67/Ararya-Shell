import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services

IconButton {
    implicitWidth: 30
    implicitHeight: 28
    tone: Theme.variant
    property string panel: ""        // opens when you point at it; a click keeps it open
    onHoveredChanged: if (panel) Shell.point(panel, hovered, mapToItem(null, 0, height / 2).y, QsWindow.window?.screen?.name ?? "")
    function open(name) { Shell.popout(name, mapToItem(null, 0, height / 2).y); }
}
