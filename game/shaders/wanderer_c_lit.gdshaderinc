// Wanderer C's lit materials: Lambert with hemisphere ambient exactly like
// lit.gdshaderinc (renders linear light; resolve.gdshader tone-maps and fogs it), plus
// one readability term: `top_light` adds a soft cool light from the sky to surfaces
// that face up, so under the far top-down camera his hood and shoulders separate from each
// other and from the warm floor, even away from the torches.
//
// A second readability term, `rim_light`: a cool sky rim along his silhouette (surfaces seen
// edge-on that do not face down), so he never sinks into his own shadow on the floor
// when the flame is in front of him. Both terms are ambient light: they scale with
// the albedo, so dark parts stay dark.
//
// Optional features, switched on by defines in the including shader:
//   SWAY    hanging cloth, as in lit.gdshaderinc (sway / ripple, hang weight in UV2.x).
//   ARMS    (with SWAY) the cloth lies over the upper arms: vertices are pushed out of a
//           capsule around each arm (arm_a -> arm_b, in the mesh's space, set every frame
//           by MantleFollow in wanderer_model_c.gd). Low hang weight (the collar) stays put.
//   CUTOUT  alpha-tested torn edges from the map's alpha (stays in the opaque pass).
//   LINING  back faces are darkened (the inside of the hood stays in shadow).
//
// Direct light is Lambert like the built-in, except that a light very close to him
// (his own hand flame, the fireball over his head) is softened above `light_knee`
// toward `light_max`, so the flame warms his cloth without bleaching the charcoal hood
// white or turning the dark leather orange.
// A directional light (the desert's sun) is never softened.
#include "res://shaders/common.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);
uniform bool use_map = false;
uniform sampler2D map : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec2 map_repeat = vec2(1.0);
uniform vec3 emissive : source_color = vec3(0.0);
uniform vec3 top_light = vec3(1.15, 1.3, 1.55);  // linear, cool: soft light from the night sky
uniform vec3 rim_light = vec3(2.3, 2.55, 3.0);   // linear, cool: the sky rim on his outline

#ifdef SWAY
uniform vec3 sway = vec3(0.0);
uniform float ripple = 0.0;
#ifdef ARMS
uniform vec3 arm_a[2];
uniform vec3 arm_b[2];
uniform float arm_radius = 0.09;

vec3 push_out(vec3 v, vec3 a, vec3 b, float r) {
	vec3 ab = b - a;
	float t = clamp(dot(v - a, ab) / max(dot(ab, ab), 1e-6), 0.0, 1.0);
	vec3 d = v - (a + ab * t);
	float len = length(d);
	if (len < r && len > 1e-5) {
		return v + d / len * (r - len);
	}
	return v;
}
#endif

void vertex() {
	float w = UV2.x;
	vec3 off = sway * (w * w);
	float ph = TIME * 2.7 + UV.x * 19.0;
	off.xz += ripple * w * 0.035 * vec2(sin(ph), cos(ph * 0.83 + 1.3));
	vec2 out_dir = normalize(VERTEX.xz + vec2(0.0, 1e-4));
	off.xz -= min(dot(off.xz, out_dir), 0.0) * out_dir;
	vec3 v = VERTEX + off;
#ifdef ARMS
	float stick = smoothstep(0.03, 0.1, w);
	for (int i = 0; i < 2; i++) {
		v = mix(v, push_out(v, arm_a[i], arm_b[i], arm_radius), stick);
	}
#endif
	VERTEX = v;
}
#endif

#ifdef CUTOUT
uniform float cutout = 0.5;
#endif
#ifdef LINING
uniform float lining = 0.25;
#endif

uniform float light_knee = 0.8;  // linear irradiance where a light starts to soften
uniform float light_max = 2.4;

void light() {
#ifndef BUILTIN_LIGHT
	vec3 l = ATTENUATION * LIGHT_COLOR * clamp(dot(NORMAL, LIGHT), 0.0, 1.0) / PI;
	float m = max(max(l.r, l.g), l.b);
	if (m > light_knee && !LIGHT_IS_DIRECTIONAL) {  // the sun is far away: plain Lambert
		float over = m - light_knee;
		l *= (light_knee + over / (1.0 + over / max(light_max - light_knee, 1e-3))) / m;
	}
	DIFFUSE_LIGHT += l;
#else
	DIFFUSE_LIGHT += ATTENUATION * LIGHT_COLOR * clamp(dot(NORMAL, LIGHT), 0.0, 1.0) / PI;
#endif
}

void fragment() {
	vec4 c = albedo;
	if (use_map) {
		vec2 t = UV * map_repeat;  // UVs are in Three's convention (v up)
		c *= texture(map, vec2(t.x, 1.0 - t.y));
	}
	ALBEDO = c.rgb;
#ifdef LINING
	if (!FRONT_FACING) {
		ALBEDO *= lining;
	}
#endif
#ifdef CUTOUT
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = cutout;
#endif
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.0;
	EMISSION = emissive;
	vec3 world_n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 amb = hemisphere(world_n) + top_light * max(world_n.y, 0.0)
		+ rim_light * (edge * edge * edge * clamp(world_n.y + 0.4, 0.0, 1.0));
	IRRADIANCE = vec4(amb / PI, 1.0);
}
