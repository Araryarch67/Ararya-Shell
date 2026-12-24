import QtQuick
import qs.config
import qs.components
import qs.services

// Color sliders. With gradient: several colors and an angle
Column {
    id: root
    property bool gradient: false
    property var value                       // "rgba(..)" or { colors, angle }
    signal put(var v)
    readonly property var colors: gradient ? (value?.colors ?? (value ? [value] : [])) : [value]
    property int index: 0
    property real h: 0
    property real s: 0
    property real l: 0
    property real a: 1
    property bool ready: false
    leftPadding: 18; rightPadding: 18; topPadding: 4; bottomPadding: 14
    spacing: 8

    function load() {
        const q = Hypr.qt(colors[index]);
        if (Hypr.pack(Qt.hsla(h, s, l, a)) === Hypr.pack(q) && ready) return;   // keeps the hue of grey
        if (q.hslHue >= 0) h = q.hslHue;
        s = q.hslSaturation; l = q.hslLightness; a = colors[index] ? q.a : 1;
        ready = true;
    }
    Component.onCompleted: load()
    onIndexChanged: { ready = false; load(); }
    onValueChanged: if (!hold.running) load()
    Timer { id: hold; interval: 900; onTriggered: root.load() }
    function send(list, angle) { put(gradient ? { colors: list, angle: angle ?? value?.angle ?? 0 } : list[0]); }
    function touch() { hold.restart(); const list = [...colors]; list[index] = Hypr.pack(Qt.hsla(h, s, l, a)); send(list); }

    component Line: Row {
        id: line
        property string name
        property real at
        property string say
        signal moved(real v)
        spacing: 12
        Label { width: 86; anchors.verticalCenter: parent.verticalCenter; text: line.name; color: Theme.variant; font.pixelSize: Theme.px(12) }
        Slider { width: root.width - 36 - 86 - 50 - 24; value: line.at; onMoved: v => line.moved(v); onScrolled: n => line.moved(Math.max(0, Math.min(1, line.at + n * 0.02))) }
        Label { width: 50; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight; text: line.say; color: Theme.dim; font.pixelSize: Theme.px(12) }
    }

    Row {
        visible: root.gradient
        spacing: 8
        Repeater {
            model: root.colors
            Rectangle {
                id: dot
                required property var modelData
                required property int index
                width: 30; height: 30; radius: 15
                color: Hypr.qt(modelData)
                border { width: root.index === index ? 3 : 1; color: root.index === index ? Theme.text : Theme.line }
                StateLayer { onClicked: root.index = dot.index }
            }
        }
        Btn { height: 30; visible: root.colors.length < 10; icon: "add"; word: "Color"; onClicked: root.send([...root.colors, root.colors[root.colors.length - 1] ?? "rgba(ffffffff)"]) }
        Btn { height: 30; visible: root.colors.length > 1; icon: "remove"; word: "This one"; onClicked: { const list = root.colors.filter((c, i) => i !== root.index); root.index = Math.max(0, root.index - 1); root.send(list); } }
    }
    Line { name: "Hue"; at: root.h; say: Math.round(root.h * 360) + "\u00b0"; onMoved: v => { root.h = Math.min(v, 0.999); root.touch(); } }
    Line { name: "Saturation"; at: root.s; say: Math.round(root.s * 100) + "%"; onMoved: v => { root.s = v; root.touch(); } }
    Line { name: "Lightness"; at: root.l; say: Math.round(root.l * 100) + "%"; onMoved: v => { root.l = v; root.touch(); } }
    Line { name: "Opacity"; at: root.a; say: Math.round(root.a * 100) + "%"; onMoved: v => { root.a = v; root.touch(); } }
    Line { visible: root.gradient && root.colors.length > 1; name: "Angle"; at: (root.value?.angle ?? 0) / 360; say: Math.round(root.value?.angle ?? 0) + "\u00b0"; onMoved: v => root.send(root.colors, Math.round(v * 360)) }
}
