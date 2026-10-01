shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, fog_disabled, shadows_disabled, cull_disabled;
#include "res://shaders/common.gdshaderinc"
uniform vec3 color = vec3(1.0);
uniform float opacity = 0.22;
void fragment() {
	float radius = length((UV - vec2(0.5)) * 2.0);
	float falloff = exp(-radius * radius * 5.0) * (1.0 - smoothstep(0.65, 1.0, radius));
	ALBEDO = sketch_output(color);
	ALPHA = falloff * opacity;
}
