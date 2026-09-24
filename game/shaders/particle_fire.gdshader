shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, fog_disabled, shadows_disabled, cull_disabled, skip_vertex_transform;

#include "res://shaders/particle.gdshaderinc"

void fragment() {
	float a = particle_alpha(UV);
	if (a < 0.0) {
		discard;
	}
	ALBEDO = sketch_output(v_color.rgb);
	ALPHA = a;
}
