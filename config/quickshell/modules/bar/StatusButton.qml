import QtQuick
import qs.config
import qs.components
import qs.services

IconButton {
    implicitWidth: 30
    implicitHeight: 28
    tone: Theme.variant
    function open(name) { Shell.popout(name, mapToItem(null, 0, height / 2).y); }
}
