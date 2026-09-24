shader_type spatial;
// Low-lying mist layer: MeshLambertMaterial with a drifting alpha map. It is transparent,
// so it must output a finished color (see common.gdshaderinc); it therefore does its own
// Lambert lighting from the scene's point lights (mist receives no shadows in the sketch).
render_mode unshaded, blend_mix, depth_draw_never, fog_disabled, shadows_disabled;

#include "res://shaders/common.gdshaderinc"

const int MAX_LIGHTS = 16;

uniform vec4 albedo : source_color = vec4(1.0);
uniform float opacity = 0.2;
uniform sampler2D alpha_map : filter_linear_mipmap, repeat_enable;
uniform vec2 map_repeat = vec2(1.0);
uniform vec2 map_offset = vec2(0.0);
// Point lights in world space: xyz = position, w = range; color = linear rgb * Three intensity.
uniform int light_count = 0;
uniform vec4 light_pos_range[MAX_LIGHTS];
uniform vec3 light_color[MAX_LIGHTS];

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 t = UV * map_repeat + map_offset;  // Three's UV convention (v up)
	float a = texture(alpha_map, vec2(t.x, 1.0 - t.y)).g;
	vec3 n = vec3(0.0, 1.0, 0.0);
	vec3 irradiance = hemisphere(n);
	for (int i = 0; i < light_count; i++) {
		vec3 to_light = light_pos_range[i].xyz - world_pos;
		float d = length(to_light);
		float window = clamp(1.0 - pow(d / light_pos_range[i].w, 4.0), 0.0, 1.0);
		float atten = window * window / max(d * d, 0.01);
		irradiance += max(dot(n, to_light / d), 0.0) * light_color[i] * atten;
	}
	ALBEDO = sketch_fog(sketch_output(irradiance * albedo.rgb / PI), -VERTEX.z);
	ALPHA = opacity * a;
}
