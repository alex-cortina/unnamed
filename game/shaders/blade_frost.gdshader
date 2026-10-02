shader_type spatial;
// Frost Blade's ice, laid over the sword (material_overlay): a crust of frost in patches over the blade, thickest
// at its edges, white to pale blue, with tiny ice crystals that catch the light and twinkle. `to_blade` takes world
// space into the sword's own (WandererModel.build_sword: the blade down -Y, from `base_y` to `tip_y`; its edge toward
// +X); the grip, above the base, stays bare.
render_mode unshaded, blend_add, depth_draw_never, fog_disabled, shadows_disabled, cull_disabled;

#include "res://shaders/common.gdshaderinc"

uniform mat4 to_blade;
uniform float base_y = -0.19;
uniform float tip_y = -0.97;
uniform vec3 frost = vec3(0.32, 0.5, 0.62);   // linear: the crust ...
uniform vec3 crystal = vec3(1.4, 1.7, 2.0);   // ... and its glinting crystals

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
	vec2 p = vec2(blade_pos.x, blade_pos.y) * 30.0;
	float n = noise(p) * 0.6 + noise(p * 2.7) * 0.3 + noise(p * 7.0) * 0.1;
	float facing = abs(dot(NORMAL, VIEW));
	float crust = smoothstep(0.42, 0.62, n + 0.25 * (1.0 - facing));  // patches, thicker at the rims
	// crystals: a fine grid of cells, a few lit, each twinkling at its own pace
	vec2 cell = floor(p * 3.0);
	float h = hash(cell);
	float twinkle = step(0.9, h) * pow(max(0.0, sin(TIME * (2.0 + 4.0 * h) + h * 40.0)), 8.0);
	vec2 in_cell = fract(p * 3.0) - 0.5;
	float spark = twinkle * (1.0 - smoothstep(0.0, 0.3, length(in_cell))) * crust;
	ALBEDO = sketch_output((frost * crust + crystal * spark) * mask);
}
