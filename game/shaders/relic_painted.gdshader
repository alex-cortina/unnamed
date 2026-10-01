shader_type spatial;
// Preserve the concept's painted values while retaining some dynamic light and shadow.
render_mode diffuse_lambert, specular_disabled, fog_disabled, cull_disabled;
uniform sampler2D map : source_color, filter_linear_mipmap_anisotropic;
void fragment() {
	vec3 painted = texture(map, UV).rgb;
	ALBEDO = painted * 0.30;
	EMISSION = painted * 0.70;
	ROUGHNESS = 0.85;
}
