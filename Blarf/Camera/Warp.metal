#include <metal_stdlib>
using namespace metal;
#include <SceneKit/scn_metal>  // after the namespace: its types are unqualified

// The funhouse-mirror pass for WarpFilter (Blarf/Filters/WarpFilters.swift): after SceneKit has
// drawn the frame (camera picture and props), this redraws it with round spots bulged out or
// pinched in, from up to eight filters of up to four spots each (ScreenBend.swift). Each spot is a float4:
//   xy  its centre on screen, 0...1 from the top-left corner
//   z   its radius, as a fraction of the screen's height (0 turns the spot off)
//   w   strength: above 0 bulges (magnifies, up to about 0.9), below 0 pinches

// SceneKit hands a technique's symbols to a shader only as members of a struct called "symbols";
// as separate arguments they all arrive as zero.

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

struct WarpSymbols {
    float4 spot0;
    float4 spot1;
    float4 spot2;
    float4 spot3;
    float4 spot4;
    float4 spot5;
    float4 spot6;
    float4 spot7;
    float4 spot8;
    float4 spot9;
    float4 spot10;
    float4 spot11;
    float4 spot12;
    float4 spot13;
    float4 spot14;
    float4 spot15;
    float4 spot16;
    float4 spot17;
    float4 spot18;
    float4 spot19;
    float4 spot20;
    float4 spot21;
    float4 spot22;
    float4 spot23;
    float4 spot24;
    float4 spot25;
    float4 spot26;
    float4 spot27;
    float4 spot28;
    float4 spot29;
    float4 spot30;
    float4 spot31;
    float4 cameraPlace;   // a, b, c, d of the screen-to-camera-image transform
    float4 cameraShift;   // tx, ty; z 1 when there is a camera picture to paint; w 1 for linear colour
    float aspect;
};

fragment half4 blarf_warp_fragment(WarpVertexOut in [[stage_in]],
                                   texture2d<float, access::sample> colorSampler [[texture(0)]],
                                   texture2d<float, access::sample> cameraY [[texture(1)]],
                                   texture2d<float, access::sample> cameraCbCr [[texture(2)]],
                                   constant WarpSymbols &symbols [[buffer(0)]]) {
    constexpr sampler s(coord::normalized, address::clamp_to_edge, filter::linear);
    float2 uv = in.uv;
    uv = warp_spot(uv, symbols.spot0, symbols.aspect);
    uv = warp_spot(uv, symbols.spot1, symbols.aspect);
    uv = warp_spot(uv, symbols.spot2, symbols.aspect);
    uv = warp_spot(uv, symbols.spot3, symbols.aspect);
    uv = warp_spot(uv, symbols.spot4, symbols.aspect);
    uv = warp_spot(uv, symbols.spot5, symbols.aspect);
    uv = warp_spot(uv, symbols.spot6, symbols.aspect);
    uv = warp_spot(uv, symbols.spot7, symbols.aspect);
    uv = warp_spot(uv, symbols.spot8, symbols.aspect);
    uv = warp_spot(uv, symbols.spot9, symbols.aspect);
    uv = warp_spot(uv, symbols.spot10, symbols.aspect);
    uv = warp_spot(uv, symbols.spot11, symbols.aspect);
    uv = warp_spot(uv, symbols.spot12, symbols.aspect);
    uv = warp_spot(uv, symbols.spot13, symbols.aspect);
    uv = warp_spot(uv, symbols.spot14, symbols.aspect);
    uv = warp_spot(uv, symbols.spot15, symbols.aspect);
    uv = warp_spot(uv, symbols.spot16, symbols.aspect);
    uv = warp_spot(uv, symbols.spot17, symbols.aspect);
    uv = warp_spot(uv, symbols.spot18, symbols.aspect);
    uv = warp_spot(uv, symbols.spot19, symbols.aspect);
    uv = warp_spot(uv, symbols.spot20, symbols.aspect);
    uv = warp_spot(uv, symbols.spot21, symbols.aspect);
    uv = warp_spot(uv, symbols.spot22, symbols.aspect);
    uv = warp_spot(uv, symbols.spot23, symbols.aspect);
    uv = warp_spot(uv, symbols.spot24, symbols.aspect);
    uv = warp_spot(uv, symbols.spot25, symbols.aspect);
    uv = warp_spot(uv, symbols.spot26, symbols.aspect);
    uv = warp_spot(uv, symbols.spot27, symbols.aspect);
    uv = warp_spot(uv, symbols.spot28, symbols.aspect);
    uv = warp_spot(uv, symbols.spot29, symbols.aspect);
    uv = warp_spot(uv, symbols.spot30, symbols.aspect);
    uv = warp_spot(uv, symbols.spot31, symbols.aspect);
    half4 drawn = half4(colorSampler.sample(s, uv));
    // The camera picture under it all, where SceneKit didn't draw it itself (CameraBackdrop.swift).
    if (symbols.cameraShift.z > 0.5 && drawn.a < 1.0h) {
        float2 at = float2(symbols.cameraPlace.x * uv.x + symbols.cameraPlace.z * uv.y + symbols.cameraShift.x,
                           symbols.cameraPlace.y * uv.x + symbols.cameraPlace.w * uv.y + symbols.cameraShift.y);
        float y = cameraY.sample(s, at).r;
        float2 cbcr = cameraCbCr.sample(s, at).rg - 0.5;
        float3 rgb = saturate(float3(y + 1.402 * cbcr.y, y - 0.344136 * cbcr.x - 0.714136 * cbcr.y, y + 1.772 * cbcr.x));
        if (symbols.cameraShift.w > 0.5) rgb = select(pow((rgb + 0.055) / 1.055, 2.4), rgb / 12.92, rgb <= 0.04045);
        drawn += half4(half3(rgb), 1.0h) * (1.0h - drawn.a);
    }
    return drawn;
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

struct SquishSymbols {
    float4 at0;
    float4 move0;
    float4 at1;
    float4 move1;
    float4 at2;
    float4 move2;
    float4 at3;
    float4 move3;
    float4 at4;
    float4 move4;
    float4 at5;
    float4 move5;
    float4 at6;
    float4 move6;
    float4 at7;
    float4 move7;
    float4 at8;
    float4 move8;
    float4 at9;
    float4 move9;
    float4 at10;
    float4 move10;
    float4 at11;
    float4 move11;
    float aspect;
};

fragment half4 blarf_squish_fragment(WarpVertexOut in [[stage_in]],
                                   texture2d<float, access::sample> colorSampler [[texture(0)]],
                                   constant SquishSymbols &symbols [[buffer(0)]]) {
    constexpr sampler s(coord::normalized, address::clamp_to_edge, filter::linear);
    float2 uv = in.uv;
    uv = squish_step(uv, symbols.at11, symbols.move11, symbols.aspect);
    uv = squish_step(uv, symbols.at10, symbols.move10, symbols.aspect);
    uv = squish_step(uv, symbols.at9, symbols.move9, symbols.aspect);
    uv = squish_step(uv, symbols.at8, symbols.move8, symbols.aspect);
    uv = squish_step(uv, symbols.at7, symbols.move7, symbols.aspect);
    uv = squish_step(uv, symbols.at6, symbols.move6, symbols.aspect);
    uv = squish_step(uv, symbols.at5, symbols.move5, symbols.aspect);
    uv = squish_step(uv, symbols.at4, symbols.move4, symbols.aspect);
    uv = squish_step(uv, symbols.at3, symbols.move3, symbols.aspect);
    uv = squish_step(uv, symbols.at2, symbols.move2, symbols.aspect);
    uv = squish_step(uv, symbols.at1, symbols.move1, symbols.aspect);
    uv = squish_step(uv, symbols.at0, symbols.move0, symbols.aspect);
    return half4(colorSampler.sample(s, uv));
}
