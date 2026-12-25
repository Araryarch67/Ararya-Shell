#version 440
// Every style of the visualizer in one pass on the graphics card: a distance to the shape gives its edge and its glow.
// Rebuild after a change: /usr/lib/qt6/bin/qsb --glsl "300 es,330" -o spectrum.frag.qsb spectrum.frag
// The idea of one pass with glow, peaks and a reflection comes from Ryoku (GPL-3.0); the code is our own.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    mat4 l0; mat4 l1; mat4 l2; mat4 l3; mat4 l4; mat4 l5;      // levels, 16 in each
    mat4 p0; mat4 p1; mat4 p2; mat4 p3; mat4 p4; mat4 p5;      // peaks
    vec4 one; vec4 two;
    vec2 res;
    float style;      // 0 bars 1 split 2 dots 3 blocks 4 wave 5 ribbon 6 radial 7 orb
    float bands;
    float folded;     // bass in the middle
    float glow;
    float mirrored;   // a reflection under the bars
    float peaks;
    float bass;
    float time;
};
const float PI = 3.14159265;

float pick(mat4 m, int j) { return m[j - 4 * (j / 4)][j / 4]; }
float raw(int i, bool peak) {
    int m = i / 16, j = i - 16 * m;
    if (peak) return m == 0 ? pick(p0, j) : m == 1 ? pick(p1, j) : m == 2 ? pick(p2, j) : m == 3 ? pick(p3, j) : m == 4 ? pick(p4, j) : pick(p5, j);
    return m == 0 ? pick(l0, j) : m == 1 ? pick(l1, j) : m == 2 ? pick(l2, j) : m == 3 ? pick(l3, j) : m == 4 ? pick(l4, j) : pick(l5, j);
}
float at(float i, bool peak) {
    i = clamp(i, 0.0, bands - 1.0);
    if (folded > 0.5) i = min(bands - 1.0, floor(abs(i - (bands - 1.0) * 0.5) * 2.0));
    return raw(int(i + 0.5), peak);
}
// a smooth line through the bands, x from 0 to 1
float curve(float x, bool peak) {
    float f = clamp(x, 0.0, 1.0) * (bands - 1.0), i = floor(f), t = f - i;
    float a = at(i - 1.0, peak), b = at(i, peak), c = at(i + 1.0, peak), d = at(i + 2.0, peak);
    // a B-spline: it never overshoots
    float u = 1.0 - t;
    return (u * u * u * a + (3.0 * t * t * t - 6.0 * t * t + 4.0) * b + (-3.0 * t * t * t + 3.0 * t * t + 3.0 * t + 1.0) * c + t * t * t * d) / 6.0;
}
float box(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
float cover(float d) { return clamp(0.5 - d, 0.0, 1.0); }
vec3 hue(float x) { return mix(one.rgb, two.rgb, folded > 0.5 ? abs(x - 0.5) * 2.0 : x); }

void main() {
    vec2 p = qt_TexCoord0 * res;
    float pad = 4.0 + 14.0 * glow, soft = 3.0 + 11.0 * glow, side = min(res.x, res.y);
    float alpha = 0.0, halo = 1e4, lit = 0.0, x = 0.0, strength = 1.0;

    if (style < 3.5) {                                   // bars, split, dots, blocks
        float room = res.x - 2.0 * pad, slot = room / bands, hw = max(1.0, slot * 0.29);
        bool mid = style > 0.5 && style < 1.5, reflect_ = mirrored > 0.5 && !mid;
        float base = mid ? res.y * 0.5 : reflect_ ? res.y * 0.76 : res.y - pad;
        float tall = max(4.0, mid ? res.y - 2.0 * pad : base - pad);
        if (reflect_ && p.y > base + 2.0) {              // look at the bar above, squeezed and fading
            float deep = (p.y - base - 2.0) / max(1.0, res.y - base - 2.0);
            strength = 0.34 * (1.0 - deep) * (1.0 - deep);
            p.y = base - (p.y - base - 2.0) * 2.4;
        }
        float here = floor((p.x - pad) / slot);
        x = clamp((p.x - pad) / room, 0.0, 1.0);
        for (float k = -1.0; k < 1.5; k += 1.0) {
            float i = here + k;
            if (i < 0.0 || i > bands - 0.5) continue;
            float v = at(i, false), cx = pad + (i + 0.5) * slot, h = max(2.0 * hw, v * tall), d;
            if (mid) d = box(p - vec2(cx, base), vec2(hw, h * 0.5), hw);
            else if (style > 1.5 && style < 2.5) {
                float y = base - hw - (tall - 2.0 * hw) * v;
                d = length(p - vec2(cx, y)) - hw;
                float trail = cover(abs(p.x - cx) - hw * 0.45) * step(y, p.y) * step(p.y, base);
                alpha = max(alpha, trail * 0.42 * (1.0 - clamp((p.y - y) / max(1.0, base - y), 0.0, 1.0)));
            } else if (style > 2.5) {
                float seg = max(4.0, hw * 1.25), n = floor(tall / seg), on = max(1.0, ceil(v * n)), row = floor((base - p.y) / seg);
                float cell = box(vec2(p.x - cx, base - p.y - (row + 0.5) * seg), vec2(hw, seg * 0.5 - max(0.8, seg * 0.14)), min(2.0, hw * 0.5));
                if (row >= 0.0 && row < n) alpha = max(alpha, cover(cell) * (row < on ? 1.0 : 0.07));
                d = box(p - vec2(cx, base - on * seg * 0.5), vec2(hw, on * seg * 0.5), 2.0);
                halo = min(halo, max(d, 0.0)); d = 1e4;
            } else d = box(p - vec2(cx, base - h * 0.5), vec2(hw, h * 0.5), hw);
            alpha = max(alpha, cover(d)); halo = min(halo, max(d, 0.0));
            if (peaks > 0.5 && !(style > 1.5 && style < 2.5)) {
                float q = at(i, true), up = max(2.0 * hw, q * tall), th = clamp(hw * 0.45, 1.0, 2.2);
                float e = mid ? min(box(p - vec2(cx, base - up * 0.5 - th - 3.0), vec2(hw, th), th), box(p - vec2(cx, base + up * 0.5 + th + 3.0), vec2(hw, th), th))
                              : box(p - vec2(cx, base - min(up, tall - 2.0 * th) - th - 3.0), vec2(hw, th), th);
                alpha = max(alpha, cover(e) * 0.85 * smoothstep(0.02, 0.08, q));
            }
        }
        lit = mid ? abs(p.y - base) * 2.0 / tall : (base - p.y) / tall;
    } else if (style < 4.5) {                            // wave
        float room = res.x - 2.0 * pad, base = res.y - 2.0, tall = base - pad;
        x = clamp((p.x - pad) / room, 0.0, 1.0);
        float ends = smoothstep(0.0, 0.06, x) * smoothstep(1.0, 0.94, x), e = 1.5 / room;
        float y = base - curve(x, false) * ends * tall, slope = (curve(x + e, false) - curve(x - e, false)) * tall / 3.0;
        float d = abs(p.y - y) / sqrt(1.0 + slope * slope) - 1.3;
        float back = base - curve(x, true) * ends * tall;
        alpha = max(cover(d), 0.5 * cover(y - p.y) * pow(clamp(1.0 - (p.y - y) / max(1.0, base - y + 6.0), 0.0, 1.0), 1.4));
        if (peaks > 0.5) alpha = max(alpha, 0.16 * cover(back - p.y));
        halo = max(d, 0.0); lit = (base - p.y) / tall;
        strength = smoothstep(0.0, 0.01, x) * smoothstep(1.0, 0.99, x);
    } else if (style < 5.5) {                            // ribbon: threads that cross each other
        x = clamp(p.x / res.x, 0.0, 1.0);
        float ends = sin(PI * x), amp = curve(x, false) * ends * ends * (res.y * 0.5 - pad), e = 1.0 / res.x;
        for (float k = 0.0; k < 4.5; k += 1.0) {
            float w = x * (7.0 + k * 1.3) + time * (1.1 + k * 0.23) + k * 1.9, size = amp * (1.0 - k * 0.13);
            float d = abs(p.y - res.y * 0.5 - sin(w) * size) / sqrt(1.0 + pow(cos(w) * size * (7.0 + k * 1.3) * e, 2.0)) - (1.2 - k * 0.12);
            alpha = max(alpha, cover(d) * (1.0 - k * 0.15)); halo = min(halo, max(d, 0.0) + k * 1.5);
        }
        lit = abs(p.y - res.y * 0.5) / (res.y * 0.5); strength = smoothstep(0.0, 0.08, ends);
    } else {
        vec2 q = p - res * 0.5; float r = length(q), turn = time * 0.12, ang = atan(q.x, -q.y);
        if (style < 6.5) {                               // radial
            float inner = side * (0.235 + 0.02 * bass), tall = side * 0.5 - inner - pad, slot = 2.0 * PI / bands;
            float t = mod(ang - turn + 4.0 * PI, 2.0 * PI), here = floor(t / slot), hw = max(1.0, inner * slot * 0.29);
            x = t / (2.0 * PI);
            for (float k = -1.0; k < 1.5; k += 1.0) {
                float i = mod(here + k + bands, bands), a = t - (here + k + 0.5) * slot, v = at(i, false), h = max(2.0 * hw, v * tall);
                vec2 s = vec2(sin(a), cos(a)) * r;
                float d = box(s - vec2(0.0, inner + h * 0.5), vec2(hw, h * 0.5), hw);
                alpha = max(alpha, cover(d)); halo = min(halo, max(d, 0.0));
                if (peaks > 0.5) { float u = at(i, true); alpha = max(alpha, cover(length(s - vec2(0.0, inner + max(2.0 * hw, u * tall) + hw + 3.0)) - min(hw, 1.8)) * 0.85 * smoothstep(0.02, 0.08, u)); }
            }
            alpha = max(alpha, cover(abs(r - inner + hw + 5.0) - 0.6) * 0.45);
            lit = (r - inner) / tall;
        } else {                                         // orb: one soft closed shape, the same on both sides
            float t = abs(mod(ang - turn + PI + 4.0 * PI, 2.0 * PI) - PI) / PI, v, u;
            if (folded > 0.5) { v = curve(0.5 + t * 0.5, false); u = curve(0.5 + t * 0.5, true); } else { v = curve(t, false); u = curve(t, true); }
            float inner = side * (0.22 + 0.035 * bass), tall = side * 0.5 - inner - pad;
            float d = r - inner - v * tall, ring = abs(d) - 1.3;
            x = t; if (folded > 0.5) x = 0.5 + t * 0.5;
            alpha = max(cover(ring), cover(d) * (0.12 + 0.5 * smoothstep(inner * 0.35, inner + v * tall, r)));
            if (peaks > 0.5) alpha = max(alpha, cover(abs(r - inner - u * tall - 5.0) - 0.7) * 0.4);
            halo = max(ring, 0.0); lit = (r - inner) / tall;
        }
    }
    float shine = glow * 0.55 * exp(-halo / soft) * (0.75 + 0.5 * bass) * (1.0 - alpha);
    vec3 col = mix(hue(x), vec3(1.0), 0.22 * clamp(lit, 0.0, 1.0));
    // nothing may stop hard at the border
    vec2 rim = min(qt_TexCoord0 * res, res - qt_TexCoord0 * res);
    shine *= smoothstep(0.0, pad, min(rim.x, rim.y + (style > 0.5 && style < 1.5 || style > 4.5 ? 0.0 : pad * 0.6)));
    float a = clamp(alpha + shine, 0.0, 1.0) * strength * qt_Opacity;
    fragColor = vec4(col * a, a);
}
