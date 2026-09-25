shader_type spatial;
// Wanderer B's hood: double-sided cloth like lit_cloth.gdshader (Lambert + hemisphere
// ambient in linear light, resolved by resolve.gdshader), but the inside of the hood is
// kept in deep shadow, so the face opening reads as a dark hollow and not as lit walls.
// The face opening itself is cut out of the map's alpha (alpha scissor, opaque pass).
render_mode diffuse_lambert, specular_disabled, fog_disabled, shadows_disabled, cull_disabled;

#include "res://shaders/common.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);
uniform bool use_map = false;
uniform sampler2D map : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec2 map_repeat = vec2(1.0);
uniform vec3 emissive : source_color = vec3(0.0);
uniform float inside = 0.1;  // albedo scale on the inner (back) faces

void fragment() {
	vec4 c = albedo;
	if (use_map) {
		vec2 t = UV * map_repeat;  // UVs are in Three's convention (v up)
		c *= texture(map, vec2(t.x, 1.0 - t.y));
	}
	ALBEDO = c.rgb * (FRONT_FACING ? 1.0 : inside);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.0;
	EMISSION = emissive;
	vec3 world_n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	IRRADIANCE = vec4(hemisphere(world_n) / PI, 1.0);
}
