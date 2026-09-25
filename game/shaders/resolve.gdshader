shader_type spatial;
// Full-screen pass drawn right after the opaque geometry: tone-maps, sRGB-encodes and
// fogs the lit scene the way the sketch does, and fills empty pixels with the sky.
// Everything transparent is drawn after this (see common.gdshaderinc).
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
		// nothing drawn here: the sky, the sketch's clear color in the dungeon
		// the view ray through this pixel: from a point on the near plane to one further
		// along it (works for perspective and orthographic cameras alike)
		vec4 a = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 1.0, 1.0);
		vec4 b = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 0.5, 1.0);
		vec3 dir = normalize((INV_VIEW_MATRIX * vec4(b.xyz / b.w - a.xyz / a.w, 0.0)).xyz);
		ALBEDO = mix(fog_srgb, sky_srgb, smoothstep(0.0, 0.3, dir.y));
	} else {
		vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
		ALBEDO = sketch_fog(sketch_output(texture(screen_tex, SCREEN_UV).rgb), -view.z / view.w);
	}
	ALPHA = 1.0;
}
