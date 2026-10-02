shader_type spatial;
// Phoenix Form's wing of fire: a flat card (ElementalAbilities._tick_wings) shaped into a wing here. UV.x runs from the
// shoulder (0) out to the tip (1); UV.y from the leading edge (0, forward) back to the feather tips (1). The leading
// edge curves back toward the tip; the trailing edge is a row of pointed feathers, longest out toward the tip. Inside,
// fire flows from the leading edge back along the feathers: yellow-white near the front, orange, then red at the
// feather tips. Additive, after the resolve pass (finished sRGB). `open` (0..1) fades it with the wing's unfolding.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://shaders/common.gdshaderinc"

uniform float open = 0.0;
uniform float feathers = 7.0;
uniform vec3 hot = vec3(3.2, 2.2, 0.9);    // linear: the front of the fire ...
uniform vec3 flame = vec3(2.0, 0.65, 0.1); // ... its body ...
uniform vec3 ember = vec3(0.8, 0.12, 0.02); // ... and the feather tips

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
	float s = UV.x;
	float d = UV.y;
	// the wing's outline
	float lead = 0.02 + 0.22 * s * s;
	float k = fract(s * feathers);
	float point = pow(1.0 - abs(2.0 * k - 1.0), 0.7);  // (each feather comes to a point)
	float trail = 0.55 + (0.2 + 0.25 * s) * point;
	float mask = smoothstep(lead, lead + 0.04, d) * (1.0 - smoothstep(trail - 0.05, trail, d));
	mask *= smoothstep(0.0, 0.06, s) * (1.0 - smoothstep(0.94, 1.0, s));
	// the fire, flowing back along the feathers
	vec2 p = vec2(s * 7.0, d * 5.0 - TIME * 4.0);
	float n = noise(p) * 0.6 + noise(p * 2.3 + vec2(TIME * 1.3, 0.0)) * 0.4;
	float back = clamp((d - lead) / max(trail - lead, 0.01), 0.0, 1.0);  // 0 at the front, 1 at the feather tip
	vec3 col = mix(hot, flame, smoothstep(0.0, 0.45, back));
	col = mix(col, ember, smoothstep(0.55, 1.0, back));
	float glow = mask * (0.55 + 0.65 * n) * (1.0 - 0.5 * back);
	ALBEDO = sketch_output(col * glow * open);
}
