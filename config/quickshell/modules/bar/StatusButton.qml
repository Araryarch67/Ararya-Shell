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
    onHoveredChanged: if (panel) Shell.point(panel, hovered, at(), QsWindow.window?.screen?.name ?? "")
    function open(name) { Shell.popout(name, at()); }
    function at() { const p = mapToItem(null, width / 2, height / 2); return Theme.flat ? p.x : p.y; }
}
