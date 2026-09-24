shader_type spatial;
// Solid unlit HDR color (the fireball core: an opaque MeshBasicMaterial, fog off).
// Drawn right after the resolve pass, so it outputs a finished color like the effects.
render_mode unshaded, blend_mix, depth_draw_always, fog_disabled, shadows_disabled;

#include "res://shaders/common.gdshaderinc"

uniform vec3 color = vec3(1.0);  // linear, may exceed 1

void fragment() {
	ALBEDO = sketch_output(color);
	ALPHA = 1.0;
}
