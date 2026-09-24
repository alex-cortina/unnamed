shader_type spatial;
// The black void inside the hood (MeshBasicMaterial 0x000000; fogged by the resolve pass).
render_mode unshaded, fog_disabled, shadows_disabled;

void fragment() {
	ALBEDO = vec3(0.0);
}
