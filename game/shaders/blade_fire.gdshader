shader_type spatial;
// Flame Blade's heat, laid over the sword (material_overlay): the blade glows like metal fresh from the forge, deep
// red, hotter toward its edges and its tip, with bright cracks of orange-yellow heat that crawl slowly toward the guard
// and flicker. `to_blade` takes world space into the sword's own (WandererModel.build_sword: the blade down -Y, from
// `base_y` to `tip_y`; its edge toward +X); the grip, above the base, stays cool.
render_mode unshaded, blend_add, depth_draw_never, fog_disabled, shadows_disabled, cull_disabled;

#include "res://shaders/common.gdshaderinc"

uniform mat4 to_blade;
uniform float base_y = -0.19;
uniform float tip_y = -0.97;
uniform vec3 ember = vec3(0.55, 0.08, 0.01);  // linear: the glowing metal ...
uniform vec3 crack = vec3(3.2, 1.3, 0.25);    // ... and its cracks of heat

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

// thin bright lines where the noise crosses its middle (ridged noise)
float ridges(vec2 p) {
	return 1.0 - abs(noise(p) * 2.0 - 1.0);
}

void fragment() {
	float t = (blade_pos.y - base_y) / (tip_y - base_y);
	float mask = smoothstep(-0.03, 0.06, t) * (1.0 - smoothstep(0.95, 1.02, t));
	float facing = abs(dot(NORMAL, VIEW));
	vec2 p = vec2(blade_pos.x * 22.0, blade_pos.y * 11.0 - TIME * 0.35);
	float lines = pow(ridges(p) * 0.65 + ridges(p * 2.1 + 7.3) * 0.35, 6.0);
	float flicker = 0.8 + 0.2 * noise(vec2(TIME * 6.0, t * 4.0));
	float heat = 0.55 + 0.45 * t + 0.5 * pow(1.0 - facing, 2.0);  // hotter toward the tip and at the edges
	vec3 glow = ember * heat + crack * lines * flicker;
	ALBEDO = sketch_output(glow * mask);
}
