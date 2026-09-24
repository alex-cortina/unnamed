shader_type spatial;
// Full-screen pass drawn right after the opaque geometry: tone-maps, sRGB-encodes and
// fogs the lit scene the way the sketch does, and fills empty pixels with the
// background color. Everything transparent is drawn after this (see common.gdshaderinc).
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled, skip_vertex_transform;

#include "res://shaders/common.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 0.5, 1.0);
}

void fragment() {
	float depth = texture(depth_tex, SCREEN_UV).r;
	if (depth <= 0.0) {
		ALBEDO = FOG_SRGB;  // nothing drawn here: the sketch's clear color
	} else {
		vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
		ALBEDO = sketch_fog(sketch_output(texture(screen_tex, SCREEN_UV).rgb), -view.z / view.w);
	}
	ALPHA = 1.0;
}
