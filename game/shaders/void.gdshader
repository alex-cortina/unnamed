shader_type spatial;
// The black void inside the hood (MeshBasicMaterial 0x000000; fogged by the resolve pass).
// At full Spirit Form (`spirit` 1, as the body's SPIRIT in lit.gdshaderinc) it is gone with the solid body: the
// see-through green body (spirit_ghost.gdshader) is all there is of his head then.
render_mode unshaded, fog_disabled, shadows_disabled;

instance uniform float spirit = 0.0;

void fragment() {
	if (spirit >= 0.999) {
		discard;
	}
	ALBEDO = vec3(0.0);
}
