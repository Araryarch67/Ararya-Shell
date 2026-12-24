import QtQuick
import qs.config
import qs.components

// Tombol ikon, slider, dan angka persen
Row {
    id: root
    property string icon
    property real value
    property bool off: false
    signal moved(real v)
    signal scrolled(int step)
    signal iconClicked()
    width: parent?.width ?? 0
    spacing: 8
    IconButton { id: btn; icon: root.icon; size: 20; tone: root.off ? Theme.dim : Theme.accent; onClicked: root.iconClicked() }
    Slider {
        width: root.width - btn.width - pct.width - 16
        anchors.verticalCenter: parent.verticalCenter
        value: root.value; off: root.off
        onMoved: v => root.moved(v)
        onScrolled: s => root.scrolled(s)
    }
    Label { id: pct; width: 36; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight; text: Math.round(root.value * 100) + "%"; color: Theme.variant }
}
