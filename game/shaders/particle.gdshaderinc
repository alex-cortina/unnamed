// Soft round camera-facing particle, sized in world units (the sketch's GL points).
// Instance transform: origin = position, uniform scale = size. INSTANCE_CUSTOM = rgba.
#include "res://shaders/common.gdshaderinc"

varying vec4 v_color;

void vertex() {
	vec3 center = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float size = length(MODELVIEW_MATRIX[0].xyz);
	VERTEX = center + vec3(VERTEX.xy * size, 0.0);
	v_color = INSTANCE_CUSTOM;
}

// Returns the blend alpha, or a negative value when the fragment should be discarded.
float particle_alpha(vec2 uv) {
	float r = length(uv - 0.5) * 2.0;
	float mask = 1.0 - smoothstep(0.0, 1.0, r);
	if (mask <= 0.0 || v_color.a <= 0.0) {
		return -1.0;
	}
	return v_color.a * mask * mask;
}
