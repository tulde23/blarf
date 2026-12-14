#include <metal_stdlib>
using namespace metal;
#include <SceneKit/scn_metal>  // after the namespace: its types are unqualified

// The funhouse-mirror pass for WarpFilter (Blarf/Filters/WarpFilters.swift): after SceneKit has
// drawn the frame (camera picture and props), this redraws it with up to four round spots bulged
// out or pinched in. Each spot is a float4:
//   xy  its centre on screen, 0...1 from the top-left corner
//   z   its radius, as a fraction of the screen's height (0 turns the spot off)
//   w   strength: above 0 bulges (magnifies, up to about 0.9), below 0 pinches

struct WarpVertexIn {
    float4 position [[attribute(SCNVertexSemanticPosition)]];
};

struct WarpVertexOut {
    float4 position [[position]];
    float2 uv;
};

vertex WarpVertexOut blarf_warp_vertex(WarpVertexIn in [[stage_in]]) {
    WarpVertexOut out;
    out.position = in.position;
    out.uv = float2((in.position.x + 1.0) * 0.5, 1.0 - (in.position.y + 1.0) * 0.5);
    return out;
}

/// Where a pixel at `uv` should take its colour from, for one spot. Smooth all the way to the
/// spot's edge, where it changes nothing, so there's no seam.
static float2 warp_spot(float2 uv, float4 spot, float aspect) {
    if (spot.z <= 0.0 || spot.w == 0.0) return uv;
    float2 d = uv - spot.xy;
    d.x *= aspect;                       // measure in screen heights, so spots are round
    float r = length(d) / spot.z;
    if (r >= 1.0) return uv;
    float fall = (1.0 - r) * (1.0 - r);
    d *= 1.0 - clamp(spot.w, -1.5, 0.9) * fall;
    d.x /= aspect;
    return spot.xy + d;
}

fragment half4 blarf_warp_fragment(WarpVertexOut in [[stage_in]],
                                   texture2d<float, access::sample> colorSampler [[texture(0)]],
                                   constant float4 &spot0 [[buffer(0)]],
                                   constant float4 &spot1 [[buffer(1)]],
                                   constant float4 &spot2 [[buffer(2)]],
                                   constant float4 &spot3 [[buffer(3)]],
                                   constant float &aspect [[buffer(4)]]) {
    constexpr sampler s(coord::normalized, address::clamp_to_edge, filter::linear);
    float2 uv = in.uv;
    uv = warp_spot(uv, spot0, aspect);
    uv = warp_spot(uv, spot1, aspect);
    uv = warp_spot(uv, spot2, aspect);
    uv = warp_spot(uv, spot3, aspect);
    return half4(colorSampler.sample(s, uv));
}
