import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services

// One of the power buttons
Rectangle {
    id: btn
    required property int index
    required property var menu
    readonly property var modelData: menu.items[index]
    readonly property bool sel: menu.index === index
    readonly property bool sure: menu.armed === index
    width: 80; height: 80
    radius: area.pressed ? 12 : (sel ? 28 : 20)
    color: sure ? Theme.critical : (sel ? Theme.selected : Theme.card)
    Enter { of: btn; order: btn.index; dx: 60; dy: 0; zoom: 0.7 }
    scale: area.pressed ? 0.94 : 1
    Behavior on scale { Anim { type: Anim.FastSpatial } }
    Behavior on radius { Anim { type: Anim.FastSpatial } }
    Behavior on color { CAnim {} }
    Icon {
        anchors.centerIn: parent
        text: btn.sure ? "check" : btn.modelData.glyph
        size: 34
        color: btn.sure ? Theme.base : (btn.sel ? Theme.selectedText : Theme.text)
    }
    StateLayer {
        id: area
        onPositionChanged: menu.index = btn.index
        onClicked: { menu.index = btn.index; menu.run(btn.index); }
    }
}
