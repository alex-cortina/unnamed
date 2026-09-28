shader_type spatial;
// Full-screen pass drawn right after the opaque geometry: tone-maps, sRGB-encodes and
// fogs the lit scene the way the sketch does, and fills empty pixels with the sky.
// Everything transparent is drawn after this (see common.gdshaderinc).
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled, skip_vertex_transform;

#include "res://shaders/common.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

// The painted look (grade_amount of it, a global: 0 in the dungeon, 1 in the prison yard): the lit scene graded
// like the concept painting at sunset. Warmer (the shadows toward warm umber, the lights toward gold), a little more
// contrast, a warm glow of haze across the top of the screen (the low sun behind the far walls), and the screen's
// edges, most of all its bottom, darker (the eye drawn in to the middle).
global uniform float grade_amount;
const vec3 GRADE_SHADOW = vec3(1.02, 0.92, 0.72);  // multiplied into the dark tones ...
const vec3 GRADE_LIGHT = vec3(1.08, 0.98, 0.80);   // ... and into the light ones
const float GRADE_CONTRAST = 0.18;                 // an S curve round the middle grey
const float GRADE_SATURATION = 1.06;
const vec3 GRADE_HAZE = vec3(1.0, 0.62, 0.30);     // the glow across the top (screened in)
const float GRADE_HAZE_TOP = 0.34;                 // its strength at the top edge ...
const float GRADE_HAZE_REACH = 0.55;               // ... gone this far down the screen
const float GRADE_VIGNETTE = 0.42;                 // how much darker the corners are
const float GRADE_BOTTOM = 0.22;                   // and the bottom edge, besides

vec3 grade(vec3 c, vec2 uv) {
	float luma = dot(c, vec3(0.2126, 0.7152, 0.0722));
	vec3 g = c * mix(GRADE_SHADOW, GRADE_LIGHT, smoothstep(0.1, 0.7, luma));
	g = mix(vec3(dot(g, vec3(0.2126, 0.7152, 0.0722))), g, GRADE_SATURATION);
	g = clamp(g, 0.0, 1.0);
	g = mix(g, g * g * (3.0 - 2.0 * g), GRADE_CONTRAST);
	float haze = GRADE_HAZE_TOP * pow(1.0 - smoothstep(0.0, GRADE_HAZE_REACH, uv.y), 1.5);
	g = 1.0 - (1.0 - g) * (1.0 - GRADE_HAZE * haze);
	vec2 d = (uv - 0.5) * vec2(1.0, 1.15);
	float v = 1.0 - GRADE_VIGNETTE * smoothstep(0.25, 0.85, length(d)) - GRADE_BOTTOM * smoothstep(0.55, 1.0, uv.y);
	return mix(c, g * v, grade_amount);
}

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
		ALBEDO = grade(sketch_fog(sketch_output(texture(screen_tex, SCREEN_UV).rgb), -view.z / view.w), SCREEN_UV);
	}
	ALPHA = 1.0;
}
