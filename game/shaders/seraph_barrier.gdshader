shader_type spatial;
// Seraph Form's barrier: a faint gold bubble round the player while it holds (ElementalAbilities). Additive, drawn
// after the resolve pass: nearly clear where it faces the eye, glowing at its rim, with slow bands of light rising
// over it. `strength` (0..1) fades it in and out; `flash` (0..1) brightens it as a blow lands on it.
render_mode unshaded, blend_add, depth_draw_never, cull_back, fog_disabled, shadows_disabled;

#include "res://shaders/common.gdshaderinc"

uniform vec3 gold = vec3(1.0, 0.72, 0.3);  // linear
uniform float strength = 0.0;
uniform float flash = 0.0;

varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);
	float bands = 0.5 + 0.5 * sin(local.y * 14.0 - TIME * 3.0);
	float glow = 0.05 + 0.6 * rim + 0.08 * bands * (0.3 + rim);
	ALBEDO = sketch_output(gold * glow * strength * (1.0 + 2.5 * flash));
}
