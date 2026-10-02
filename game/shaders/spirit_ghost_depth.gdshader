shader_type spatial;
// Spirit Form's body, its first pass (see spirit_ghost.gdshader): only depth, nothing shows, so the next pass colours
// just the body's front-most surface.
render_mode unshaded, blend_mix, depth_draw_always, cull_back, fog_disabled, shadows_disabled;

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
