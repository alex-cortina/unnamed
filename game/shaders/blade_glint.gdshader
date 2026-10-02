shader_type spatial;
// Sharpened Blade's glint: a bright band that runs down the blade, laid over the sword (material_overlay).
// The blade runs from `base` to `tip` (world space, set each frame); `sweep` is where the band is along it
// (0 at the base, 1 at the tip; outside 0..1 it is off the blade). The grip, above the base, never shines.
render_mode unshaded, blend_add, depth_draw_never, fog_disabled, shadows_disabled, cull_disabled;

#include "res://shaders/common.gdshaderinc"

uniform vec3 base = vec3(0.0);
uniform vec3 tip = vec3(0.0, -1.0, 0.0);
uniform float sweep = -1.0;
uniform float width = 0.09;  // the band's half width, along the blade (0..1)
uniform vec3 color = vec3(1.6, 1.45, 1.1);  // linear, may exceed 1

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 along = tip - base;
	float t = dot(world_pos - base, along) / max(dot(along, along), 1e-5);
	float band = 1.0 - smoothstep(0.0, width, abs(t - sweep));
	band *= step(0.0, t) * step(t, 1.0);
	ALBEDO = sketch_output(color * band);
}
