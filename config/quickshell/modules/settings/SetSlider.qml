import QtQuick
import qs.config
import qs.components

SetRow {
    id: root
    property string key
    property real from: 0
    property real to: 1
    property real step: 1
    property var show: v => String(v)
    function put(v) {
        const n = Math.round((Math.max(from, Math.min(to, v)) - from) / step) * step + from;
        Config.s[key] = Number(n.toFixed(3));
    }
    Slider {
        width: 220
        anchors.verticalCenter: parent.verticalCenter
        value: (Config.s[root.key] - root.from) / (root.to - root.from)
        onMoved: v => root.put(root.from + v * (root.to - root.from))
        onScrolled: s => root.put(Config.s[root.key] + s * root.step)
    }
    Label { width: 52; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight; text: root.show(Config.s[root.key]); color: Theme.variant }
}
