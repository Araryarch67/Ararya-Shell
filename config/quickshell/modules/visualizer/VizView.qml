import QtQuick
import Quickshell
import qs.config
import qs.services

// Draws the sound levels in the chosen style, in the wallpaper colors, with one shader (spectrum.frag)
ShaderEffect {
    id: root
    readonly property var styles: ["bars", "split", "dots", "blocks", "wave", "ribbon", "radial", "orb"]
    function pack(list, k) { const v = i => list[k * 16 + i] ?? 0; return Qt.matrix4x4(v(0), v(1), v(2), v(3), v(4), v(5), v(6), v(7), v(8), v(9), v(10), v(11), v(12), v(13), v(14), v(15)); }
    readonly property var l0: pack(Spectrum.levels, 0)
    readonly property var l1: pack(Spectrum.levels, 1)
    readonly property var l2: pack(Spectrum.levels, 2)
    readonly property var l3: pack(Spectrum.levels, 3)
    readonly property var l4: pack(Spectrum.levels, 4)
    readonly property var l5: pack(Spectrum.levels, 5)
    readonly property var p0: pack(Spectrum.peaks, 0)
    readonly property var p1: pack(Spectrum.peaks, 1)
    readonly property var p2: pack(Spectrum.peaks, 2)
    readonly property var p3: pack(Spectrum.peaks, 3)
    readonly property var p4: pack(Spectrum.peaks, 4)
    readonly property var p5: pack(Spectrum.peaks, 5)
    readonly property color one: Theme.accent
    readonly property color two: Theme.accent2
    readonly property vector2d res: Qt.vector2d(width, height)
    readonly property real style: Math.max(0, styles.indexOf(Config.s.vizStyle))
    readonly property real bands: Math.min(96, Spectrum.bands)
    readonly property real folded: Config.s.vizMirror ? 1 : 0
    readonly property real glow: Config.s.vizGlow
    readonly property real mirrored: Config.s.vizReflect ? 1 : 0
    readonly property real peaks: Config.s.vizPeaks ? 1 : 0
    readonly property real bass: Spectrum.bass
    readonly property real time: Config.calm ? 0 : Spectrum.time
    fragmentShader: "file://" + Quickshell.shellPath("modules/visualizer/spectrum.frag.qsb")
    opacity: Spectrum.silent && !Spectrum.demo ? 0 : 1
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: 600; easing.type: Easing.InOutQuad } }
}
