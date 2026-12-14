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

// The Squishy filter's pass (SquishyFilter in Blarf/Filters/SquishyFilter.swift): finger drags
// that smear the picture like putty. Each drag is two float4s:
//   at    xy where the dragged bit is now (0...1 from the top-left), z the finger's radius as a
//         fraction of the screen's height, w 1 when the slot is in use
//   move  xy how far it was dragged, in the same 0...1 units
// Slot 0 is the oldest drag; they're undone newest first, so later drags push on earlier ones.

static float2 squish_step(float2 uv, float4 at, float4 move, float aspect) {
    if (at.w <= 0.0 || at.z <= 0.0) return uv;
    float2 d = uv - at.xy;
    d.x *= aspect;
    float r = length(d) / at.z;
    if (r >= 1.0) return uv;
    float w = 1.0 - r * r;
    return uv - move.xy * (w * w);
}

fragment half4 blarf_squish_fragment(WarpVertexOut in [[stage_in]],
                                     texture2d<float, access::sample> colorSampler [[texture(0)]],
                                     constant float4 &at0 [[buffer(0)]],
                                     constant float4 &move0 [[buffer(1)]],
                                     constant float4 &at1 [[buffer(2)]],
                                     constant float4 &move1 [[buffer(3)]],
                                     constant float4 &at2 [[buffer(4)]],
                                     constant float4 &move2 [[buffer(5)]],
                                     constant float4 &at3 [[buffer(6)]],
                                     constant float4 &move3 [[buffer(7)]],
                                     constant float4 &at4 [[buffer(8)]],
                                     constant float4 &move4 [[buffer(9)]],
                                     constant float4 &at5 [[buffer(10)]],
                                     constant float4 &move5 [[buffer(11)]],
                                     constant float4 &at6 [[buffer(12)]],
                                     constant float4 &move6 [[buffer(13)]],
                                     constant float4 &at7 [[buffer(14)]],
                                     constant float4 &move7 [[buffer(15)]],
                                     constant float4 &at8 [[buffer(16)]],
                                     constant float4 &move8 [[buffer(17)]],
                                     constant float4 &at9 [[buffer(18)]],
                                     constant float4 &move9 [[buffer(19)]],
                                     constant float4 &at10 [[buffer(20)]],
                                     constant float4 &move10 [[buffer(21)]],
                                     constant float4 &at11 [[buffer(22)]],
                                     constant float4 &move11 [[buffer(23)]],
                                     constant float &aspect [[buffer(24)]]) {
    constexpr sampler s(coord::normalized, address::clamp_to_edge, filter::linear);
    float2 uv = in.uv;
    uv = squish_step(uv, at11, move11, aspect);
    uv = squish_step(uv, at10, move10, aspect);
    uv = squish_step(uv, at9, move9, aspect);
    uv = squish_step(uv, at8, move8, aspect);
    uv = squish_step(uv, at7, move7, aspect);
    uv = squish_step(uv, at6, move6, aspect);
    uv = squish_step(uv, at5, move5, aspect);
    uv = squish_step(uv, at4, move4, aspect);
    uv = squish_step(uv, at3, move3, aspect);
    uv = squish_step(uv, at2, move2, aspect);
    uv = squish_step(uv, at1, move1, aspect);
    uv = squish_step(uv, at0, move0, aspect);
    return half4(colorSampler.sample(s, uv));
}
