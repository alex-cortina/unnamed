shader_type spatial;
// The sword special's crescent wave (special_wave.gd): unlit, additive, its colour times each vertex's alpha (soft at
// its edges and tips), times `fade` (the whole wave fading as it goes).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://shaders/common.gdshaderinc"

uniform vec3 color = vec3(1.0);  // linear, may exceed 1
uniform float fade = 1.0;

void fragment() {
	ALBEDO = sketch_output(color * COLOR.a * fade);
	ALPHA = 1.0;
}
