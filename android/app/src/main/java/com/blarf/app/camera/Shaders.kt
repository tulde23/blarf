package com.blarf.app.camera

internal object Shaders {
    /** The whole screen, from gl_VertexID; uv is 0...1 from the top-left. */
    const val SCREEN_VERTEX = """#version 300 es
out vec2 uv;
void main() {
    vec2 p = vec2(gl_VertexID & 1, gl_VertexID >> 1);
    uv = vec2(p.x, 1.0 - p.y);
    gl_Position = vec4(p * 2.0 - 1.0, 0.0, 1.0);
}"""

    /** The camera picture, mirrored and cropped to fill. */
    const val CAMERA = """#version 300 es
precision highp float;
in vec2 uv;
uniform sampler2D picture;
uniform vec2 shown;
out vec4 color;
void main() {
    vec2 p = (uv - 0.5) * shown + 0.5;
    color = vec4(texture(picture, vec2(1.0 - p.x, p.y)).rgb, 1.0);
}"""

    const val PROP_VERTEX = """#version 300 es
layout(location = 0) in vec3 position;
layout(location = 1) in vec3 normal;
layout(location = 2) in vec2 texturePoint;
uniform mat4 world;
uniform mat4 projection;
out vec3 at;
out vec3 facing;
out vec2 uv;
void main() {
    vec4 p = world * vec4(position, 1.0);
    at = p.xyz;
    facing = transpose(inverse(mat3(world))) * normal;
    uv = texturePoint;
    gl_Position = projection * p;
}"""

    /** Blinn-Phong with one light above the camera's left shoulder and one at the camera. The
     *  output is premultiplied. */
    const val PROP = """#version 300 es
precision highp float;
in vec3 at;
in vec3 facing;
in vec2 uv;
uniform sampler2D picture;
uniform bool textured;
uniform bool cutout;
uniform bool lit;
uniform bool oneSided;
uniform vec3 tint;
uniform vec3 glow;
uniform float opacity;
uniform float rim;
uniform float shine;
uniform float gloss;
out vec4 color;
void main() {
    vec4 base = vec4(tint, 1.0);
    if (textured) base *= texture(picture, uv);
    if (cutout && base.a < 0.02) discard;
    if (!lit) {
        color = base * opacity;
        return;
    }
    vec3 n = normalize(facing);
    vec3 v = normalize(-at);
    float turned = dot(n, v);
    if (turned < 0.0) {
        if (oneSided) discard;
        n = -n;
        turned = -turned;
    }
    vec3 key = normalize(vec3(-0.35, 0.7, 0.65));
    float light = 0.42 + 0.5 * max(dot(n, key), 0.0) + 0.22 * turned;
    float spark = pow(max(dot(n, normalize(key + v)), 0.0), gloss) * shine;
    float alpha = clamp(opacity + rim * pow(1.0 - turned, 2.5), 0.0, 1.0);
    color = vec4((min(base.rgb * light, 1.0) + glow) * alpha + spark, alpha);
}"""

    const val PARTICLE_VERTEX = """#version 300 es
layout(location = 0) in vec4 placeAndSize;
layout(location = 1) in float angle;
layout(location = 2) in vec4 tint;
uniform mat4 projection;
out vec2 uv;
out vec4 shade;
void main() {
    vec2 corner = vec2(gl_VertexID & 1, gl_VertexID >> 1);
    uv = vec2(corner.x, 1.0 - corner.y);
    shade = tint;
    vec2 p = (corner - 0.5) * placeAndSize.w;
    float c = cos(angle), s = sin(angle);
    gl_Position = projection * vec4(placeAndSize.xyz + vec3(c * p.x - s * p.y, s * p.x + c * p.y, 0.0), 1.0);
}"""

    const val PARTICLE = """#version 300 es
precision highp float;
in vec2 uv;
in vec4 shade;
uniform sampler2D picture;
out vec4 color;
void main() {
    color = texture(picture, uv) * shade;
    if (color.a < 0.004) discard;
}"""

    /** Room for eight funhouse filters at once (the most that can be worn), of up to four spots
     *  each. */
    const val SPOTS = 32

    /** Puts the finished picture on screen, bent if the filter says so. The same arithmetic as
     *  the iPhone's Warp.metal. */
    const val PRESENT = """#version 300 es
precision highp float;
in vec2 uv;
uniform sampler2D picture;
uniform int spotCount;
uniform bool smeared;
uniform vec4 spots[$SPOTS];
uniform vec4 at[12];
uniform vec4 moved[12];
uniform float aspect;
out vec4 color;

vec2 spot(vec2 uv, vec4 s) {
    if (s.z <= 0.0 || s.w == 0.0) return uv;
    vec2 d = uv - s.xy;
    d.x *= aspect;
    float r = length(d) / s.z;
    if (r >= 1.0) return uv;
    float fall = (1.0 - r) * (1.0 - r);
    d *= 1.0 - clamp(s.w, -1.5, 0.9) * fall;
    d.x /= aspect;
    return s.xy + d;
}

vec2 smear(vec2 uv, vec4 a, vec4 m) {
    if (a.w <= 0.0 || a.z <= 0.0) return uv;
    vec2 d = uv - a.xy;
    d.x *= aspect;
    float r = length(d) / a.z;
    if (r >= 1.0) return uv;
    float w = 1.0 - r * r;
    return uv - m.xy * (w * w);
}

void main() {
    vec2 p = uv;
    for (int i = 0; i < spotCount; i++) p = spot(p, spots[i]);
    if (smeared) for (int i = 11; i >= 0; i--) p = smear(p, at[i], moved[i]);
    color = vec4(texture(picture, vec2(p.x, 1.0 - p.y)).rgb, 1.0);
}"""
}
