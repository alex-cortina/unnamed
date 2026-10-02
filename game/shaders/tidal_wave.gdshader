shader_type spatial;
// Tidal Wave's wall of water (ElementalAbilities._tick_waves): a curved sheet rolling forward. UV.x runs across it
// (0..1), UV.y up its face from the floor (0) to the crest (1). Deep blue at its foot, lighter up its face, a white
// foam crest that churns; streaks of water run up the face as it rolls. Drawn after the resolve pass (finished sRGB),
// see-through at its foot, its two ends, and as it collapses (`fade`).
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://shaders/common.gdshaderinc"

uniform float fade = 1.0;
uniform vec3 deep = vec3(0.006, 0.04, 0.14);  // linear: its foot ...
uniform vec3 face = vec3(0.025, 0.14, 0.4);    // ... its face ...
uniform vec3 foam = vec3(0.8, 0.92, 1.0);      // ... its crest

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
	float x = UV.x;
	float y = UV.y;
	vec2 p = vec2(x * 14.0, y * 4.0 - TIME * 2.5);
	float n = noise(p) * 0.6 + noise(p * 2.4 + vec2(TIME * 0.7, 0.0)) * 0.4;
	vec3 col = mix(deep, face, smoothstep(0.0, 0.75, y));
	col += vec3(0.08, 0.18, 0.3) * smoothstep(0.55, 0.8, n) * y;  // (streaks running up the face)
	float churn = noise(vec2(x * 22.0 + TIME * 1.5, TIME * 3.0));
	float crest = smoothstep(0.72 - 0.12 * churn, 0.9, y);
	col = mix(col, foam, crest);
	float ends = smoothstep(0.0, 0.14, x) * (1.0 - smoothstep(0.86, 1.0, x));
	float alpha = mix(0.55, 0.92, smoothstep(0.0, 0.4, y)) * ends * fade;
	alpha *= 1.0 - smoothstep(0.97, 1.0, y) * (1.0 - churn);  // (a ragged crest)
	ALBEDO = sketch_output(col);
	ALPHA = clamp(alpha, 0.0, 1.0);
}
