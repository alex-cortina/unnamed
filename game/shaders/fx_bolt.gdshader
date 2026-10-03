shader_type spatial;
// Lightning Bolt's strike (sky_strike.gd): an unlit additive band, brightest down its middle (UV.x runs 0..1 across it)
// and fading to nothing at its edges, so the bolt glows instead of showing hard strips.
render_mode unshaded, blend_add, depth_draw_never, fog_disabled, shadows_disabled, cull_disabled;

#include "res://shaders/common.gdshaderinc"

uniform vec3 color = vec3(1.0);  // linear, may exceed 1
uniform float opacity = 1.0;
uniform float falloff = 2.0;     // higher: the bright middle is thinner

void fragment() {
	float across = max(1.0 - abs(UV.x * 2.0 - 1.0), 0.0);  // (never below 0: pow of a negative is NaN)
	ALBEDO = sketch_output(color);
	ALPHA = opacity * pow(across, falloff);
}
