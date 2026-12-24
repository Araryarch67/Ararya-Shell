import QtQuick
import qs.config

// Kurva dan durasi "expressive" Material 3, nilainya dari caelestia-shell (GPL-3.0).
// Spatial untuk gerak dan ukuran (sedikit memantul), Effects untuk warna dan opasitas.
NumberAnimation {
    enum Type { Spatial, FastSpatial, Effects, Accel, Decel }
    property int type: Anim.Spatial
    duration: [500, 350, 200, 200, 200][type] * (type === Anim.Effects ? Config.fade : Config.speed)
    easing.type: Easing.BezierSpline
    easing.bezierCurve: [
        [0.38, 1.21, 0.22, 1, 1, 1],
        [0.42, 1.67, 0.21, 0.9, 1, 1],
        [0.34, 0.8, 0.34, 1, 1, 1],
        [0.3, 0, 1, 1, 1, 1],
        [0, 0, 0, 1, 1, 1]
    ][type]
}
