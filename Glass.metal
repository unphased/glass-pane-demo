// Backdrop and the custom glass. All in points, looking straight down.
#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

static float hash(float n) { return fract(sin(n) * 43758.5453); }

/// An aquarium-ish scene: lit water, moving caustics, plants and fish.
[[ stitchable ]] half4 backdrop(float2 p, half4 c, float2 size, float t) {
    float2 uv = p / size.y;
    float3 col = mix(float3(.02, .42, .55), float3(.01, .07, .20), uv.y);
    // Caustics
    float2 q = uv * 7;
    float k = 0;
    for (int i = 0; i < 3; i++) {
        q += float2(sin(q.y * 1.3 + t * .7 + i), cos(q.x * 1.1 - t * .6 + i * 2));
        k += abs(1 / (12 * sin(q.x + q.y * .7) + .001 * sign(sin(q.x)) + 12.6));
    }
    col += float3(.3, .7, .7) * min(k * .3, .4) * (1 - uv.y * .6);
    // Plants
    for (int i = 0; i < 22; i++) {
        float n = i, h = .18 + .3 * hash(n + 3), x = (n + hash(n)) / 22 * size.x / size.y;
        float up = 1 - uv.y;
        float sway = sin(t * .9 + n + up * 7) * .025 * up / h;
        float w = .012 * (1 - up / h);
        float d = abs(uv.x - x - sway) - w;
        if (up < h) col = mix(col, mix(float3(.05, .35, .16), float3(.45, .75, .2), up / h * hash(n + 9)), smoothstep(.002, -.002, d));
    }
    // Fish
    for (int i = 0; i < 16; i++) {
        float n = i + 40, dir = hash(n) > .5 ? 1 : -1, s = .016 + .018 * hash(n + 1);
        float span = size.x / size.y + .3;
        float x = fract(hash(n + 2) + dir * t * (.018 + .025 * hash(n + 3))) * span - .15;
        float2 f = (uv - float2(x, .08 + .8 * hash(n + 4) + .012 * sin(t * 1.4 + n))) / s;
        f.x *= dir;
        float body = length(f * float2(.62, 1.25)) - .8;
        float2 g = f + float2(1.55 , 0);
        float tail = max(abs(g.y + .12 * sin(t * 7 + n)) - .75 * saturate(-g.x * .9 + .35), abs(g.x) - .5);
        float3 a = i % 3 == 0 ? float3(1, .48, .08) : i % 3 == 1 ? float3(1, .82, .2) : float3(.95, .3, .45);
        a = mix(a, float3(1), smoothstep(.09, .03, abs(f.x - .25)) * .9);
        a *= .75 + .35 * saturate(-f.y + .3);
        col = mix(col, a, smoothstep(.05, -.05, min(body, tail)));
        col = mix(col, float3(.02), smoothstep(.04, -.04, length(f - float2(.85, -.12)) - .1));
    }
    return half4(half3(col), 1);
}

static float roundedRect(float2 p, float4 r, float radius) {
    float2 h = r.zw * .5, d = abs(p - r.xy - h) - h + radius;
    return length(max(d, 0)) + min(max(d.x, d.y), 0.0) - radius;
}
static float2 normalOut(float2 p, float4 r, float radius) {
    float2 e = float2(.5, 0);
    return normalize(float2(roundedRect(p + e.xy, r, radius) - roundedRect(p - e.xy, r, radius),
                            roundedRect(p + e.yx, r, radius) - roundedRect(p - e.yx, r, radius)) + 1e-5);
}

/// `panes`: x, y, width, height, lift (0...1) for each pane.
[[ stitchable ]] half4 glass(float2 p, SwiftUI::Layer layer, device const float *panes, int count,
                             float radius, float edge) {
    float shade = 0, best = 1e5; int hit = -1; float2 light = 0; float lightUp = 0;
    for (int i = 0; i + 4 < count; i += 5) {
        float4 r = float4(panes[i], panes[i+1], panes[i+2], panes[i+3]);
        float lift = panes[i+4];
        float d = roundedRect(p, r, radius);
        if (d < best) { best = d; hit = i; }
        // The shadow drops further and spreads as the pane rises.
        float s = roundedRect(p - float2(0, 2 + 12 * lift), r, radius);
        shade = max(shade, mix(.34, .55, lift) * (1 - smoothstep(-2.0, 7 + 30 * lift, s)));
        if (lift > lightUp) { lightUp = lift; light = r.xy + r.zw * .5; }
    }
    if (best > .5) return half4(layer.sample(p).rgb * (1 - shade), 1);

    float4 r = float4(panes[hit], panes[hit+1], panes[hit+2], panes[hit+3]);
    float lift = panes[hit+4];
    float2 n = normalOut(p, r, radius);
    // Curved bevel: 1 at the rim, 0 on the flat top.
    float bevel = saturate(1 + best / edge);
    float slope = bevel * bevel;
    float bend = slope * (14 + 20 * lift);
    // Frost: a small blur on the flat, wider as the pane rises.
    float blur = mix(1.5, 7, lift) * (1 - .7 * slope);
    half3 col = 0;
    for (int i = 0; i < 24; i++) {
        float a = i * 2.39996, m = sqrt((i + .5) / 24.0) * blur;
        float2 o = float2(cos(a), sin(a)) * m - n * bend;
        col += half3(layer.sample(p + o + n * bend * .06).r, layer.sample(p + o).g, layer.sample(p + o - n * bend * .06).b);
    }
    col /= 24;
    col = mix(col, half3(.03, .05, .09), half(mix(.50, .40, lift)));
    // Rim: a key light from above, plus what the raised pane throws on its neighbours.
    float rim = smoothstep(-2.2, -.6, best);
    float key = pow(saturate(dot(n, normalize(float2(-.4, -1)))), 2.0) + .35 * pow(saturate(dot(n, normalize(float2(.4, 1)))), 3.0);
    float2 to = light - p;
    float spill = (1 - lift) * lightUp * saturate(dot(n, normalize(to + 1e-4))) * exp(-length(to) / 420);
    col += half3(.9, .97, 1) * half(rim * (.12 + key * mix(.35, .95, lift)));
    col += half3(.45, .8, 1) * half((rim + slope * .22) * spill * 1.1);
    return mix(half4(layer.sample(p).rgb * (1 - shade), 1), half4(col, 1), half(smoothstep(.5, -.5, best)));
}
