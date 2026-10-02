shader_type spatial;
// Storm Blade's charge, laid over the sword (material_overlay): a faint purple glow over the blade, with thin bright
// veins of lightning (white cores, purple edges) that crawl over it and jump to new paths many times a second, and a
// flicker over the whole. `to_blade` takes world space into the sword's own (WandererModel.build_sword: the blade
// down -Y, from `base_y` to `tip_y`; its edge toward +X); the grip, above the base, stays dark.
render_mode unshaded, blend_add, depth_draw_never, fog_disabled, shadows_disabled, cull_disabled;

#include "res://shaders/common.gdshaderinc"

uniform mat4 to_blade;
uniform float base_y = -0.19;
uniform float tip_y = -0.97;
uniform float jumps = 14.0;                   // the veins take new paths this many times a second
uniform vec3 charge = vec3(0.06, 0.02, 0.15);  // linear: the glow ...
uniform vec3 edge = vec3(1.1, 0.45, 2.4);     // ... the veins' purple edges ...
uniform vec3 core = vec3(2.6, 2.4, 3.2);      // ... and their white-hot cores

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
	float mask = smoothstep(-0.03, 0.06, t) * (1.0 - smoothstep(0.95, 1.02, t));
	float step_t = floor(TIME * jumps);  // (a new path each jump: sudden, not smooth)
	vec2 shift = vec2(hash(vec2(step_t, 1.3)), hash(vec2(step_t, 7.1))) * 50.0;
	vec2 p = vec2(blade_pos.x * 26.0, blade_pos.y * 9.0) + shift;
	float warp = noise(p * 2.0) * 0.6;
	float line = abs(noise(p + warp) * 2.0 - 1.0);  // 0 on the vein
	float vein_edge = 1.0 - smoothstep(0.0, 0.16, line);
	float vein_core = 1.0 - smoothstep(0.03, 0.07, line);
	float flicker = 0.7 + 0.3 * hash(vec2(step_t, 3.7));
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.5);
	vec3 glow = charge * (0.6 + rim) + edge * vein_edge * 0.5 + core * vein_core;
	ALBEDO = sketch_output(glow * flicker * mask);
}
