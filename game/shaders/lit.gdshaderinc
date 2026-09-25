// Lambert material with hemisphere ambient (MeshLambertMaterial + HemisphereLight).
// Renders linear light; resolve.gdshader tone-maps and fogs it.
//
// Optional features, switched on by defines in the including shader:
//   SWAY    hanging cloth: vertices move by `sway` (model space) scaled by their hang
//           weight in UV2.x (0 at the seam, 1 at the hem), plus a soft ripple. The
//           offset never pushes cloth inward toward the body's axis.
//   CUTOUT  alpha-tested holes from the map's alpha. Alpha scissor stays in the opaque
//           pass, so the surface still renders in linear light before the resolve pass.
//   GLTF    an imported model's material (e.g. the skinned wanderer, model G): UVs in
//           glTF's convention (v down, no flip), the color map filtered smoothly as the
//           model comes, and its tangent-space `normal_map`.
#include "res://shaders/common.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);
uniform bool use_map = false;
#ifdef GLTF
uniform sampler2D map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_normal_map = false;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float normal_depth = 1.0;
#else
uniform sampler2D map : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
#endif
uniform vec2 map_repeat = vec2(1.0);
uniform vec3 emissive : source_color = vec3(0.0);

#ifdef SWAY
uniform vec3 sway = vec3(0.0);
uniform float ripple = 0.0;

void vertex() {
	float w = UV2.x;
	vec3 off = sway * (w * w);
	float ph = TIME * 2.7 + UV.x * 19.0;
	off.xz += ripple * w * 0.035 * vec2(sin(ph), cos(ph * 0.83 + 1.3));
	vec2 out_dir = normalize(VERTEX.xz + vec2(0.0, 1e-4));
	off.xz -= min(dot(off.xz, out_dir), 0.0) * out_dir;
	VERTEX += off;
}
#endif

#ifdef CUTOUT
uniform float cutout = 0.5;
#endif

void fragment() {
	vec4 c = albedo;
	if (use_map) {
		vec2 t = UV * map_repeat;
#ifdef GLTF
		c *= texture(map, t);
#else
		c *= texture(map, vec2(t.x, 1.0 - t.y));  // UVs are in Three's convention (v up)
#endif
	}
#ifdef GLTF
	if (use_normal_map) {
		NORMAL_MAP = texture(normal_map, UV * map_repeat).rgb;
		NORMAL_MAP_DEPTH = normal_depth;
	}
#endif
	ALBEDO = c.rgb;
#ifdef CUTOUT
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = cutout;
#endif
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.0;
	EMISSION = emissive;
	vec3 world_n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	IRRADIANCE = vec4(hemisphere(world_n) / PI, 1.0);
}
