shader_type spatial;
// Tidal Blade's water: a thin skin of water running down the blade, laid over the sword (material_overlay).
// `to_blade` takes world space into the sword's own (WandererModel.build_sword: the blade down -Y, from `base_y` below
// the guard to `tip_y`; its edge toward +X); the grip, above the base, stays dry. Ripples flow toward the tip, with a
// wet shine on the edges that face away from the eye.
render_mode unshaded, blend_add, depth_draw_never, fog_disabled, shadows_disabled, cull_disabled;

#include "res://shaders/common.gdshaderinc"

uniform mat4 to_blade;
uniform float base_y = -0.19;
uniform float tip_y = -0.97;
uniform float flow = 1.6;  // how fast the ripples run toward the tip
uniform vec3 deep = vec3(0.03, 0.16, 0.42);  // linear: the water's own tint ...
uniform vec3 light = vec3(0.75, 1.0, 1.35);  // ... and its bright ripples and shine

varying vec3 blade_pos;

void vertex() {
	blade_pos = (to_blade * (MODEL_MATRIX * vec4(VERTEX, 1.0))).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	float t = (blade_pos.y - base_y) / (tip_y - base_y);
	float mask = smoothstep(-0.02, 0.05, t) * (1.0 - smoothstep(0.95, 1.02, t));
	vec2 p = vec2(blade_pos.x * 16.0, blade_pos.y * 9.0 + TIME * flow);
	float n = noise(p) * 0.65 + noise(p * 2.3 + vec2(TIME * 0.4, TIME * flow * 1.3)) * 0.35;
	float ripple = smoothstep(0.58, 0.78, n);
	float shine = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.5);
	vec3 water = deep + light * (ripple * 0.8 + shine * 0.55);
	ALBEDO = sketch_output(water * mask);
}
