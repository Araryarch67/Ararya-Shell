import QtQuick
import qs.config
import qs.services

// Draws a bezier or spring curve
Canvas {
    id: root
    property var spec
    property color ink: Theme.accent
    property color grid: Theme.line
    width: 64; height: 64
    onSpecChanged: requestPaint()
    onInkChanged: requestPaint()
    onPaint: {
        const g = getContext("2d");
        g.reset();
        if (!spec) return;
        const pts = [];
        if (spec.type === "spring") {
            // step response over 1 second
            const m = spec.mass || 1, k = spec.stiffness, c = spec.damping;
            let x = 0, v = 0;
            for (let i = 0; i <= 400; i++) { if (i % 4 === 0) pts.push([i / 400, x]); v += (k * (1 - x) - c * v) / m / 400; x += v / 400; }
        } else {
            const [[x0, y0], [x1, y1]] = spec.points;
            for (let i = 0; i <= 60; i++) { const t = i / 60, u = 1 - t; pts.push([3 * u * u * t * x0 + 3 * u * t * t * x1 + t * t * t, 3 * u * u * t * y0 + 3 * u * t * t * y1 + t * t * t]); }
        }
        const lo = Math.min(0, ...pts.map(p => p[1])), hi = Math.max(1, ...pts.map(p => p[1])), pad = 4;
        const px = x => pad + x * (width - 2 * pad), py = y => height - pad - (y - lo) / (hi - lo) * (height - 2 * pad);
        g.lineWidth = 1; g.strokeStyle = grid;
        g.beginPath(); g.moveTo(px(0), py(0)); g.lineTo(px(1), py(0)); g.moveTo(px(0), py(1)); g.lineTo(px(1), py(1)); g.stroke();
        g.lineWidth = 2; g.strokeStyle = ink; g.lineJoin = "round";
        g.beginPath();
        pts.forEach((p, i) => i ? g.lineTo(px(p[0]), py(p[1])) : g.moveTo(px(p[0]), py(p[1])));
        g.stroke();
    }
}
