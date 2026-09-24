// Lambert material with hemisphere ambient (MeshLambertMaterial + HemisphereLight).
// Renders linear light; resolve.gdshader tone-maps and fogs it.
#include "res://shaders/common.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);
uniform bool use_map = false;
uniform sampler2D map : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec2 map_repeat = vec2(1.0);
uniform vec3 emissive : source_color = vec3(0.0);

void fragment() {
	vec4 c = albedo;
	if (use_map) {
		vec2 t = UV * map_repeat;  // UVs are in Three's convention (v up)
		c *= texture(map, vec2(t.x, 1.0 - t.y));
	}
	ALBEDO = c.rgb;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.0;
	EMISSION = emissive;
	vec3 world_n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	IRRADIANCE = vec4(hemisphere(world_n) / PI, 1.0);
}
