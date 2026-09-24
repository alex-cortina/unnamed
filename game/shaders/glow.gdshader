shader_type spatial;
// Camera-facing additive glow sprite with a soft radial falloff (THREE.Sprite + glow texture).
render_mode unshaded, blend_add, depth_draw_never, fog_disabled, shadows_disabled, cull_disabled, skip_vertex_transform;

#include "res://shaders/common.gdshaderinc"

uniform vec3 color = vec3(1.0);  // linear
uniform float opacity = 1.0;

void vertex() {
	vec3 center = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	VERTEX = center + vec3(VERTEX.xy * size, 0.0);
}

// radial gradient stops: 0 -> 1, 0.25 -> 0.45, 0.6 -> 0.1, 1 -> 0
float glow_alpha(float r) {
	if (r < 0.25) return mix(1.0, 0.45, r / 0.25);
	if (r < 0.6) return mix(0.45, 0.1, (r - 0.25) / 0.35);
	return mix(0.1, 0.0, clamp((r - 0.6) / 0.4, 0.0, 1.0));
}

void fragment() {
	ALBEDO = sketch_output(color);
	ALPHA = opacity * glow_alpha(length(UV - 0.5) * 2.0);
}
