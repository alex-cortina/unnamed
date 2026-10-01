shader_type spatial;
render_mode diffuse_lambert, specular_disabled, fog_disabled, cull_disabled;
#include "res://shaders/common.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);
uniform bool use_map = false;
uniform sampler2D map : source_color, filter_linear_mipmap_anisotropic;
uniform bool use_normal_map = false;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform float normal_depth = 1.0;
uniform vec3 emissive : source_color = vec3(0.0);

void fragment() {
	vec3 paint = albedo.rgb;
	if (use_map) { paint *= texture(map, UV).rgb; }
	if (use_normal_map) {
		NORMAL_MAP = texture(normal_map, UV).rgb;
		NORMAL_MAP_DEPTH = normal_depth * 0.5;
	}
	ALBEDO = paint;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	// Gentle mineral glow keeps the supplied painted symbols readable in shadow.
	EMISSION = emissive + paint * 0.22;
	vec3 world_n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	IRRADIANCE = vec4(hemisphere(world_n) / PI, 1.0);
}
