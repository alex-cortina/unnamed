shader_type spatial;
// Glowing embers of a fresh scorch (additive, fog off).
render_mode unshaded, blend_add, depth_draw_never, fog_disabled, shadows_disabled;

#include "res://shaders/common.gdshaderinc"

uniform sampler2D map : filter_nearest_mipmap, repeat_disable;
uniform vec3 color = vec3(1.1, 0.16, 0.02);  // linear
uniform float opacity = 1.0;

void vertex() {
	// polygonOffset: pull toward the camera a touch so it never fights the floor
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z += 0.00003 * POSITION.w;
}

void fragment() {
	ALBEDO = sketch_output(color);
	ALPHA = opacity * texture(map, vec2(UV.x, 1.0 - UV.y)).a;
}
