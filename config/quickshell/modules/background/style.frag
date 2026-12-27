#version 440
// The wallpaper made of characters, dots, bricks, ... Rebuild: /usr/lib/qt6/bin/qsb --qt6 -o style.frag.qsb style.frag
// "source" has 4 x 4 pixels for every cell, so four looks between them are the average of a cell.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float look;       // 0 characters, 1 arcade, 2 dots, 3 pixels, 4 bricks, 5 dither, 6 lines, 7 diamonds
    float ink;        // 0 colors of the picture, 1 colors of the theme, 2 one color
    float count;      // signs in the atlas, from empty to full; four more for edges come after them
    vec2 grid;        // columns and rows
    vec2 cell;        // size of a cell in pixels of the screen
    vec4 dark;        // colors of the theme
    vec4 accent;
    vec4 light;
};
layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D atlas;

vec3 at(vec2 c) {
    vec2 s = 0.25 / grid, p = (c + 0.5) / grid;
    return 0.25 * (texture(source, p + s * vec2(-1, -1)).rgb + texture(source, p + s * vec2(1, -1)).rgb
                 + texture(source, p + s * vec2(-1, 1)).rgb + texture(source, p + s * vec2(1, 1)).rgb);
}
float luma(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
float curve(float l) { return clamp(mix(l, smoothstep(0.02, 0.92, l), 0.6), 0.0, 1.0); }
float bayer(vec2 p) {
    float v = 0.0, k = 0.5;
    for (int i = 0; i < 3; i++) { vec2 q = mod(p, 2.0); v += k * 0.5 * (q.x * (1.0 - q.y) * 2.0 + (1.0 - q.x) * q.y * 3.0 + q.x * q.y); p = floor(p / 2.0); k *= 0.25; }
    return v * 0.99;
}
// what is drawn, and what is behind it
vec3 pen(vec3 c, float l) {
    if (ink > 1.5) return accent.rgb;
    if (ink > 0.5) return l < 0.5 ? mix(mix(dark.rgb, accent.rgb, 0.45), accent.rgb, l * 2.0) : mix(accent.rgb, light.rgb, l * 2.0 - 1.0);
    return mix(c, c / max(max(c.r, max(c.g, c.b)), 0.08), 0.5);       // brighter, because only a part of the cell is filled
}
vec3 paper(vec3 c) { return ink > 0.5 ? dark.rgb : c * 0.2; }

void main() {
    vec2 g = qt_TexCoord0 * grid, id = floor(g), f = fract(g);
    vec3 c = at(id);
    float l = curve(luma(c)), px = 1.0 / cell.y, on = 0.0;
    vec3 col;
    if (look < 1.5) {
        float n = floor(min(l * count, count - 1.0));
        if (look < 0.5) {
            // along an edge the character follows its direction: | / - \ .
            float L = luma(at(id - vec2(1, 0))), R = luma(at(id + vec2(1, 0))), U = luma(at(id - vec2(0, 1))), D = luma(at(id + vec2(0, 1)));
            vec2 d = vec2((R - L) * 2.0, D - U);
            if (length(d) > 0.42) { float a = atan(d.y, d.x) / 3.14159265 * 4.0; n = count + mod(floor(a + 0.5) + 4.0, 4.0); }
        }
        vec2 s = vec2((n + clamp(f.x, 0.02, 0.98)) / (count + 4.0), f.y);
        on = texture(atlas, s).a;
        col = mix(paper(c), pen(c, l), on);
    } else if (look < 2.5) {
        vec2 p = f - 0.5; float r = sqrt(l) * 0.56;
        on = 1.0 - smoothstep(r - px, r + px, length(p));
        col = mix(paper(c), pen(c, l), on);
    } else if (look < 3.5) {
        vec3 plain = ink > 0.5 ? mix(dark.rgb, pen(c, l), l) : floor(c * 15.0 + 0.5) / 15.0;
        float gap = step(f.x, px) + step(f.y, px);
        col = plain * (1.0 - 0.16 * min(gap, 1.0));
    } else if (look < 4.5) {
        vec3 b = ink > 0.5 ? mix(dark.rgb, pen(c, l), l) : c;
        vec2 p = f - 0.5; float r = length(p), stud = 1.0 - smoothstep(0.31 - px, 0.31 + px, r);
        float rim = smoothstep(0.31 - 3.0 * px, 0.31 - px, r) * stud, lit = dot(normalize(p + 1e-4), normalize(vec2(-1, -1)));
        float shade = (1.0 - stud) * (1.0 - smoothstep(0.31, 0.44, length(p - vec2(0.05, 0.07))));
        float side = max(1.0 - smoothstep(0.0, 2.0 * px, f.x), 1.0 - smoothstep(0.0, 2.0 * px, f.y)) - max(smoothstep(1.0 - 2.0 * px, 1.0, f.x), smoothstep(1.0 - 2.0 * px, 1.0, f.y));
        col = b * (1.0 + 0.10 * stud + 0.35 * rim * lit - 0.35 * shade) + side * 0.10 * (b + 0.1);
    } else if (look < 5.5) {
        // three by three points in a cell, each on or off
        vec2 q = floor(g * 4.0); vec3 e = texture(source, (q + 0.5) / (grid * 4.0)).rgb; float t = bayer(q);
        if (ink > 0.5) col = mix(dark.rgb, pen(e, ink > 1.5 ? 1.0 : curve(luma(e))), step(t + 0.02, curve(luma(e))));
        else col = clamp(floor(e * 3.0 + t) / 3.0, 0.0, 1.0);
    } else if (look < 6.5) {
        float w = l * 0.48;
        on = 1.0 - smoothstep(w - px, w + px, abs(f.y - 0.5));
        col = mix(paper(c), pen(c, l), on * step(0.02, l));
    } else {
        vec2 p = abs(f - 0.5); float w = sqrt(l) * 0.72;
        on = 1.0 - smoothstep(w - px, w + px, p.x + p.y);
        col = mix(paper(c), pen(c, l), on);
    }
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
