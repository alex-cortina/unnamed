shader_type spatial;
// Sword swing ribbon: additive, double-sided, per-vertex HDR color carried in UV (rg) and UV2 (b).
render_mode unshaded, blend_add, depth_draw_never, fog_disabled, shadows_disabled, cull_disabled;

#include "res://shaders/common.gdshaderinc"

void fragment() {
	ALBEDO = sketch_output(vec3(UV, UV2.x));
	ALPHA = 1.0;
}
