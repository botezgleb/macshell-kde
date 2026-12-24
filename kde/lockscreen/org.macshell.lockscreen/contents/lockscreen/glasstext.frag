#version 440
// The lock screen clock's material, after iOS 26 / macOS 26:
//
//   Solid (mode 0) — Apple's vibrancy: the digits are the wallpaper behind them pushed most of the way to the tint
//                     colour (white by default), so they glow with a hint of the background's colour. Crisp, no rim.
//   Glass (mode 1) — Liquid Glass, the same material as the panels (liquidglass.frag, same constants): the distance to the
//                     digits' edge is found in the mask, a squircle bezel over it gives the normal, Snell's law the shift of the
//                     blurred wallpaper; then saturation, a light tint, sheen, the specular rim, meniscus and grain.
//
// `mask` = sharp glyph coverage; `hmap` = a softened copy that serves as the height field.
// Build:  /usr/lib/qt6/bin/qsb --qt6 -o glasstext.frag.qsb glasstext.frag      (or run ./build-shaders.sh)

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;      // this item in px
    vec2 srcSize;       // backdrop texture size in px (logical)
    vec2 srcOffset;     // this item's top-left inside the backdrop, px
    float mode;         // 0 solid … 1 glass (animatable: styles cross-fade)
    float intensity;    // solid: how far toward the tint (0.55‥0.95); glass: tint (0 clear … 1 milky)
    float refract_;     // glass: how far the rim shifts the backdrop, px
    float bevel;        // glass: width of the refracting rim, px
    vec4 tint;          // tint colour (white = none)
    vec2 lightDir;      // direction the light comes FROM (screen space, normalised)
};

layout(binding = 1) uniform sampler2D src;
layout(binding = 2) uniform sampler2D mask;
layout(binding = 3) uniform sampler2D hmap;

const float RIM = 1.35;      // the panels have 0.5 and a drawn border on top; the digits have only this to stand out by
const int   TAPS = 24;

float H(vec2 uv) { return texture(hmap, uv).a; }
vec3 bgAt(vec2 p, float lod) { return textureLod(src, clamp(p / srcSize, vec2(0.001), vec2(0.999)), lod).rgb; }

float hash12(vec2 p)
{
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

// distance to the edge of the glyph: walk outwards in 24 directions until the coverage falls below a half
float edgeDist(vec2 uv, float far)
{
    float best = far;
    for (int i = 0; i < 24; ++i) {
        float an = float(i) * 0.2617994;
        vec2 dir = vec2(cos(an), sin(an)) / itemSize;
        float prev = 1.0, step_ = far / 14.0;
        for (int j = 1; j <= 14; ++j) {
            float rr = float(j) * step_;
            if (rr - step_ >= best) break;
            float c = texture(mask, uv + dir * rr).a;
            if (c < 0.5) { best = min(best, rr - step_ * clamp((0.5 - c) / max(prev - c, 1e-3), 0.0, 1.0)); break; }
            prev = c;
        }
    }
    return best;
}

// as in liquidglass.frag
vec3 blurredDisp(vec2 q, vec2 disp, float disperse, float rad)
{
    float R = max(rad, 0.5) * 1.5, gap = R * sqrt(3.14159265 / float(TAPS));
    float lod = clamp(log2(max(gap, 1.0)) + 0.35, 0.0, 6.0);
    float rot = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715)))) * 6.2831853;
    vec3 acc = vec3(0.0); float ws = 0.0;
    for (int i = 0; i < TAPS; ++i) {
        float fi = float(i) + 0.5, r = sqrt(fi / float(TAPS)), a = fi * 2.39996323 + rot, w = exp(-2.2 * r * r);
        vec2 o = q + vec2(cos(a), sin(a)) * r * R;
        acc += w * vec3(bgAt(o + disp * (1.0 + disperse), lod).r, bgAt(o + disp, lod).g, bgAt(o + disp * (1.0 - disperse), lod).b);
        ws += w;
    }
    return acc / ws;
}

void main()
{
    vec2 uv = qt_TexCoord0;
    float a = texture(mask, uv).a;
    if (a <= 0.002) { fragColor = vec4(0.0); return; }

    vec2 p = uv * itemSize + srcOffset;
    vec3 tintC = tint.rgb;

    // ── Solid: vibrancy ──
    vec3 bgS = bgAt(p, 2.0);
    float ls = dot(bgS, vec3(0.299, 0.587, 0.114));
    bgS = mix(vec3(ls), bgS, 1.35);                      // keep the wallpaper's hue in it
    vec3 solid = mix(bgS, tintC, clamp(intensity, 0.0, 1.0)) + 0.04;

    // ── Glass: the panels' material ──
    float bz = max(bevel, 1.0);
    float t = edgeDist(uv, bz);                          // px to the edge of the digit, up to bz
    vec2 d = 1.5 / itemSize;
    vec2 gr = vec2(H(uv + vec2(d.x, 0.0)) - H(uv - vec2(d.x, 0.0)),
                   H(uv + vec2(0.0, d.y)) - H(uv - vec2(0.0, d.y)));
    float gl = length(gr);
    vec2 g = gl > 1e-5 ? -gr / gl : vec2(0.0);           // points out of the digit
    g *= smoothstep(0.0, 0.02, gl);                      // no direction on the ridge in the middle of a stroke

    float om  = 1.0 - clamp(t / bz, 0.0, 1.0);
    float om4 = om * om * om * om;
    float slope = min((om * om * om) / pow(max(1.0 - om4, 1e-3), 0.75), 7.0);
    vec3 n  = normalize(vec3(g * slope, 1.0));
    vec3 rd = refract(vec3(0.0, 0.0, -1.0), n, 1.0 / 1.5);
    vec2 disp = rd.xy / max(-rd.z, 0.2) * refract_ * 1.35;
    vec3 glass = blurredDisp(p, disp, 0.047, 1.5 * mix(0.45, 1.0, 1.0 - om));

    float l = dot(glass, vec3(0.2126, 0.7152, 0.0722));
    glass = mix(vec3(l), glass, 1.25);
    glass = mix(glass, vec3(1.0), 0.20 * intensity) + 0.020;     // the panels tint dark, under white text; here the glass itself is the text
    glass = mix(glass, glass * tintC, 0.6 * (1.0 - tintC.r * tintC.g * tintC.b));    // coloured glass when tinted
    glass += (1.0 - uv.y) * 0.030;
    glass *= 1.0 - 0.12 * exp(-t / 6.0) * clamp(g.y, 0.0, 1.0);
    glass *= 1.0 - 0.10 * exp(-t / (bz * 0.45));

    float facing = dot(g, normalize(lightDir));
    float spec   = pow(max(facing, 0.0), 1.6) + 0.55 * pow(max(-facing, 0.0), 2.2);
    float edgeHi = exp(-t / 1.1) * (0.18 + 0.78 * spec) + exp(-t / 5.0) * 0.10 * (0.30 + spec);
    glass += edgeHi * RIM * vec3(0.96, 0.98, 1.0);
    float mx = (t - bz * 0.5) / (bz * 0.2 + 1.0);
    glass += exp(-mx * mx) * 0.07 * (0.35 + spec) * RIM * vec3(0.96, 0.98, 1.0);
    glass += (hash12(gl_FragCoord.xy) + hash12(gl_FragCoord.xy * 1.7 + 17.0) - 1.0) * 0.006;

    vec3 col = mix(solid, glass, clamp(mode, 0.0, 1.0));
    fragColor = vec4(clamp(col, 0.0, 1.0) * a, a) * qt_Opacity;
}
