shader_type spatial;
// Spirit Form's body: laid over the player's meshes (material_overlay) while the dash lasts, after the resolve pass
// (so it writes finished sRGB, as every transparent thing does: see common.gdshaderinc), while lit.gdshaderinc's
// SPIRIT hides the solid body. The overlay is spirit_ghost_depth (depth only); this is its next_pass, so it colours
// just the front-most surface: the cloak's layers do not stack into darker patches. Smoothly see-through faint green,
// brighter where it faces up and at its rims. `spirit` (0..1): the value the solid body hides by (a plain uniform,
// set by ElementalAbilities: there is one player, and an instance uniform here would clash with lit's).
render_mode unshaded, blend_mix, depth_draw_never, cull_back, fog_disabled, shadows_disabled;

#include "res://shaders/common.gdshaderinc"

uniform float spirit = 0.0;
uniform vec3 green = vec3(0.12, 0.42, 0.16);  // linear
uniform vec3 glow = vec3(0.35, 0.9, 0.45);    // linear: its rims
uniform float opacity = 0.42;

void fragment() {
	vec3 world_n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	vec3 c = green * (0.55 + 0.45 * world_n.y) + glow * rim;
	ALBEDO = sketch_output(c);
	ALPHA = clamp((opacity + 0.4 * rim) * spirit, 0.0, 1.0);
}
