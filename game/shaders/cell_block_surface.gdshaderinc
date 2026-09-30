// Stone variation only: all torchlight and shadows remain dynamic.
#include "res://shaders/common.gdshaderinc"
uniform vec4 albedo : source_color = vec4(1.0);
uniform vec3 emissive : source_color = vec3(0.0);
uniform float weathering = 0.65;
varying vec3 stone_world;
#ifdef FADE
instance uniform float fade = 0.0;
instance uniform vec3 prisoner = vec3(0.0);
#endif
void vertex() { stone_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float stone_hash(vec3 p) {
    p = fract(p * 0.1031);
    p += dot(p, p.yzx + 33.33);
    return fract((p.x + p.y) * p.z);
}
float stone_noise(vec3 p) {
    vec3 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(mix(stone_hash(i), stone_hash(i + vec3(1,0,0)), f.x),
                   mix(stone_hash(i + vec3(0,1,0)), stone_hash(i + vec3(1,1,0)), f.x), f.y),
               mix(mix(stone_hash(i + vec3(0,0,1)), stone_hash(i + vec3(1,0,1)), f.x),
                   mix(stone_hash(i + vec3(0,1,1)), stone_hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}
void fragment() {
#ifdef FADE
    const float order[16] = { 0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0 };
    ivec2 q = ivec2(mod(floor(FRAGCOORD.xy), 4.0));
    vec3 prisoner_view = (VIEW_MATRIX * vec4(prisoner + vec3(0, 0.9, 0), 1.0)).xyz;
    float opening = 1.0 - smoothstep(0.85, 1.5, length(VERTEX.xy - prisoner_view.xy));
    if (!IN_SHADOW_PASS && VERTEX.z > prisoner_view.z - 0.25 && fade * opening > (order[q.x + q.y * 4] + 0.5) / 16.0) discard;
#endif
    vec3 c = albedo.rgb * COLOR.rgb;
    float broad = stone_noise(stone_world * vec3(3.8, 2.7, 3.8));
    float grain = stone_noise(stone_world * 27.0);
    float pits = smoothstep(0.22, 0.65, grain);
    float patina = mix(0.66, 1.08, broad) * mix(0.82, 1.04, pits);
    c *= mix(1.0, patina, weathering);
    c *= mix(vec3(1.0), vec3(0.80, 0.86, 0.75), weathering * (1.0 - broad) * 0.33);
    ALBEDO = c;
    ROUGHNESS = 1.0;
    METALLIC = 0.0;
    SPECULAR = 0.0;
    EMISSION = emissive;
    vec3 world_n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
    IRRADIANCE = vec4(hemisphere(world_n) / PI, 1.0);
}
