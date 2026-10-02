shader_type spatial;
// Hallowed Blade's aura, laid over the sword (material_overlay): a soft gold glow on the blade, brighter at its rims,
// with faint bands of light drifting up toward the guard, all pulsing slowly. Drawn twice: on the blade (`shell` 0),
// and as a halo, the blade puffed out `shell` metres and fading to its silhouette (next_pass). `to_blade` takes world
// space into the sword's own (WandererModel.build_sword: the blade down -Y, from `base_y` to `tip_y`); the grip, above
// the base, does not glow.
render_mode unshaded, blend_add, depth_draw_never, fog_disabled, shadows_disabled, cull_disabled;

#include "res://shaders/common.gdshaderinc"

uniform mat4 to_blade;
uniform float base_y = -0.19;
uniform float tip_y = -0.97;
uniform float shell = 0.0;
uniform float strength = 1.0;
uniform vec3 gold = vec3(1.0, 0.72, 0.3);  // linear

varying vec3 blade_pos;

void vertex() {
	VERTEX += NORMAL * shell / max(length(MODEL_MATRIX[0].xyz), 1e-4);
	blade_pos = (to_blade * (MODEL_MATRIX * vec4(VERTEX, 1.0))).xyz;
}

void fragment() {
	float t = (blade_pos.y - base_y) / (tip_y - base_y);
	float mask = smoothstep(-0.03, 0.06, t) * (1.0 - smoothstep(0.92, 1.03, t));
	float facing = abs(dot(NORMAL, VIEW));
	float pulse = 0.85 + 0.15 * sin(TIME * 3.0);
	float glow;
	if (shell > 0.0) {
		glow = 0.3 * pow(facing, 1.5);  // the halo: thick at the middle, nothing at its own edge
	} else {
		float rising = smoothstep(0.75, 1.0, sin(t * 18.0 + TIME * 4.0));  // bands drifting up toward the guard
		glow = 0.18 + 0.55 * pow(1.0 - facing, 2.5) + 0.25 * rising;
	}
	ALBEDO = sketch_output(gold * glow * pulse * mask * strength);
}
