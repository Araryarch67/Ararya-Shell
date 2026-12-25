import QtQuick
import qs.config
import qs.components
import qs.services

Column {
    id: root
    property bool reached: false         // opened by the pointer
    signal power()
    spacing: 12
    FilledSlider {
        icon: Sys.volumeIcon
        value: Sys.volume / 100
        onMoved: v => Sys.setVolume(v)
        onScrolled: s => Sys.changeVolume(s)
    }
    FilledSlider {
        visible: Sys.lightMax > 0
        icon: Sys.lightIcon
        value: Sys.light / 100
        onMoved: v => Sys.setLight(v)
        onScrolled: s => Sys.setLight(Sys.light / 100 + s * 0.05)
    }
    // the way to the power buttons without dragging
    Rectangle {
        visible: root.reached
        width: 30; height: 30; radius: more.pressed ? 9 : 15; color: Theme.surface
        Behavior on radius { Anim { type: Anim.FastSpatial } }
        Icon { anchors.centerIn: parent; text: "power_settings_new"; size: 17; color: Theme.critical }
        StateLayer { id: more; radius: 15; tint: Theme.critical; onClicked: root.power() }
    }
}
