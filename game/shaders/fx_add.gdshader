shader_type spatial;
// Unlit additive mesh (MeshBasicMaterial, AdditiveBlending, fog off).
render_mode unshaded, blend_add, depth_draw_never, fog_disabled, shadows_disabled;

#include "res://shaders/common.gdshaderinc"

uniform vec3 color = vec3(1.0);  // linear, may exceed 1
uniform float opacity = 1.0;

void fragment() {
	ALBEDO = sketch_output(color);
	ALPHA = opacity;
}
