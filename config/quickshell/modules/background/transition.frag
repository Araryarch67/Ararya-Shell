#version 440
// Wallpaper transitions. Rebuild: /usr/lib/qt6/bin/qsb --qt6 -o transition.frag.qsb transition.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;          // 0 to 1
    float style;      // 0 reveal, 1 wave, 2 dissolve, 3 fade
    float aspect;     // width / height of the screen
    vec2 cropA;       // visible part of each image
    vec2 cropB;
    vec2 origin;
};
layout(binding = 1) uniform sampler2D before;
layout(binding = 2) uniform sampler2D after;

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
// zoom around a point, then crop to the screen
vec2 look(vec2 uv, vec2 crop, float zoom, vec2 at) { return clamp(((uv - at) / zoom + at - 0.5) * crop + 0.5, 0.0, 1.0); }

void main() {
    vec2 uv = qt_TexCoord0, push = vec2(0.0), at = vec2(0.5);
    float k;          // 1 where the new wallpaper already shows
    if (style < 0.5) {
        vec2 far = max(origin, 1.0 - origin) * vec2(aspect, 1.0), d = (uv - origin) * vec2(aspect, 1.0);
        float soft = 0.22, r = t * (length(far) + soft), l = length(d);
        k = 1.0 - smoothstep(r - soft, r, l);
        push = d / max(l, 0.001) / vec2(aspect, 1.0) * 0.07;
        at = origin;
    } else if (style < 1.5) {
        float soft = 0.35, line = uv.x * 0.8 + uv.y * 0.2 + sin(uv.y * 5.0 + t * 3.0) * 0.035 + 0.035;
        k = 1.0 - smoothstep(t * (1.07 + soft) - soft, t * (1.07 + soft), line);
        push = vec2(0.06, 0.0);
    } else if (style < 2.5) {
        vec2 p = uv * vec2(aspect, 1.0) * 3.0;
        float n = noise(p) * 0.6 + noise(p * 2.3 + 7.0) * 0.28 + noise(p * 5.1 + 3.0) * 0.12, soft = 0.3;
        k = 1.0 - smoothstep(t * (1.0 + soft) - soft, t * (1.0 + soft), n);
    } else k = t;
    float edge = 4.0 * k * (1.0 - k);              // strongest in the middle of the border
    vec2 bend = uv - push * edge * (1.0 - t);
    vec3 a = texture(before, look(bend, cropA, 1.0 + 0.05 * t, at)).rgb;
    vec3 b = texture(after, look(bend, cropB, 1.0 + 0.10 * (1.0 - t), at)).rgb;
    fragColor = vec4(mix(a, b, k), 1.0) * qt_Opacity;
}
