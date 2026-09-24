shader_type spatial;
// Dark burn mark on the floor (MeshBasicMaterial 0x080605 + scorch alpha texture, fogged).
render_mode unshaded, blend_mix, depth_draw_never, fog_disabled, shadows_disabled;

#include "res://shaders/common.gdshaderinc"

uniform sampler2D map : filter_nearest_mipmap, repeat_disable;
uniform vec3 color = vec3(0.0024282, 0.0018212, 0.0015176);  // linear
uniform float opacity = 1.0;

void vertex() {
	// polygonOffset: pull toward the camera a touch so it never fights the floor
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z += 0.00002 * POSITION.w;
}

void fragment() {
	ALBEDO = sketch_fog(sketch_output(color), -VERTEX.z);
	ALPHA = opacity * texture(map, vec2(UV.x, 1.0 - UV.y)).a;
}
