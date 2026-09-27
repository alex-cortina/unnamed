shader_type spatial;
// A soft shaft of sunlight (room.gd): an additive quad along the sun's rays, faded at its sides and
// both ends. Drawn after the resolve pass, so it outputs finished sRGB (see common.gdshaderinc).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://shaders/common.gdshaderinc"

uniform vec3 color = vec3(1.0, 0.9, 0.65);  // linear
uniform float opacity = 0.1;

void fragment() {
	float side = sin(UV.x * PI);
	float ends = smoothstep(0.0, 0.3, UV.y) * (1.0 - smoothstep(0.55, 1.0, UV.y));
	ALBEDO = sketch_output(color);
	ALPHA = opacity * side * side * ends;
}
