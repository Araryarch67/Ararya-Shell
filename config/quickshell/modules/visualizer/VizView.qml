import QtQuick
import QtQuick.Shapes
import qs.config
import qs.services

// Draws the sound levels in the chosen style, in the wallpaper colors
Item {
    id: root
    readonly property string style: Config.s.vizStyle
    readonly property bool mirror: Config.s.vizMirror
    readonly property int count: Spectrum.bands
    readonly property real slot: width / Math.max(1, count)
    readonly property real thick: Math.max(2, slot * 0.55)
    readonly property real side: Math.min(width, height)

    function level(i) {
        const n = count;
        // mirrored: bass in the middle, treble on both ends
        const at = mirror ? Math.min(n - 1, Math.floor(Math.abs(i - (n - 1) / 2) * 2)) : i;
        return Spectrum.levels[at] ?? 0;
    }
    function tone(i) {
        const t = mirror ? Math.abs(i / Math.max(1, count - 1) - 0.5) * 2 : i / Math.max(1, count - 1);
        const a = Theme.accent, b = Theme.accent2;
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1);
    }

    opacity: Spectrum.silent && !Spectrum.demo ? 0 : 1
    Behavior on opacity { NumberAnimation { duration: 600; easing.type: Easing.InOutQuad } }

    Repeater {
        model: ["bars", "split", "dots"].includes(root.style) ? root.count : 0
        Rectangle {
            required property int index
            readonly property real v: root.level(index)
            x: index * root.slot + (root.slot - width) / 2
            width: root.thick
            height: root.style === "dots" ? width : Math.max(width, v * root.height)
            y: root.style === "split" ? (root.height - height) / 2
                : root.style === "dots" ? (root.height - height) * (1 - v) : root.height - height
            radius: width / 2
            color: root.tone(index)
        }
    }
    Repeater {
        model: root.style === "radial" ? root.count : 0
        Item {
            id: ray
            required property int index
            anchors.centerIn: parent
            rotation: index * 360 / root.count
            Rectangle {
                readonly property real inner: root.side * 0.26
                width: Math.max(2, 2 * Math.PI * inner / root.count * 0.55)
                height: Math.max(width, root.level(ray.index) * root.side * 0.24)
                x: -width / 2; y: -inner - height
                radius: width / 2
                color: root.tone(ray.index)
            }
        }
    }
    Loader {
        anchors.fill: parent
        active: root.style === "wave"
        sourceComponent: Shape {
            id: wave
            // smooth curve through the band levels
            readonly property string crest: {
                const n = root.count, w = root.width, h = root.height;
                const px = i => i * w / (n - 1), py = i => h - 2 - root.level(i) * (h - 4);
                let d = `M 0 ${py(0)}`;
                for (let i = 0; i < n - 1; i++) {
                    const m = (px(i) + px(i + 1)) / 2;
                    d += ` C ${m} ${py(i)} ${m} ${py(i + 1)} ${px(i + 1)} ${py(i + 1)}`;
                }
                return d;
            }
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1
                fillGradient: LinearGradient {
                    x1: 0; y1: 0; x2: 0; y2: root.height
                    GradientStop { position: 0; color: Qt.alpha(Theme.accent, 0.55) }
                    GradientStop { position: 1; color: Qt.alpha(Theme.accent, 0) }
                }
                PathSvg { path: `${wave.crest} L ${root.width} ${root.height} L 0 ${root.height} Z` }
            }
            ShapePath {
                strokeWidth: 2.5; strokeColor: Theme.accent; fillColor: "transparent"
                capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                PathSvg { path: wave.crest }
            }
        }
    }
}
