shader_type spatial;
// Maelstrom's whirlpool (maelstrom.gd): a flat disc on the ground (UV 0..1 across it), deep water spiralling in to a
// dark eye, bright arms winding round it, a ring of foam at its rim. Smooth and soft-edged (the user's taste: no hard
// strips); its edge fades into the ground.
render_mode unshaded, blend_mix, depth_draw_never, fog_disabled, shadows_disabled, cull_disabled;

#include "res://shaders/common.gdshaderinc"

uniform float spin = 0.0;       // radians it has turned (the script winds it up: faster as it grows)
uniform float fade = 1.0;       // 0..1: how much of it there is (it opens, then bursts)
uniform vec3 deep = vec3(0.02, 0.09, 0.22);
uniform vec3 water = vec3(0.08, 0.35, 0.85);
uniform vec3 foam = vec3(0.85, 0.95, 1.0);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float a = atan(p.y, p.x);
	// three arms: bright where the spiral (its angle wound tighter toward the eye) lines up
	float swirl = a * 3.0 + log(max(r, 0.02)) * 7.0 + spin;
	float arms = 0.5 + 0.5 * sin(swirl);
	arms = smoothstep(0.55, 0.95, arms);
	// a finer second spiral for streaks
	float streak = smoothstep(0.7, 1.0, 0.5 + 0.5 * sin(a * 7.0 + log(max(r, 0.02)) * 12.0 + spin * 1.6));
	vec3 col = mix(deep, water, smoothstep(0.08, 0.75, r));
	col = mix(col, foam, arms * 0.55 * smoothstep(0.1, 0.5, r));
	col = mix(col, foam, streak * 0.25 * smoothstep(0.3, 0.8, r));
	// the foam ring at the rim, broken up by the spiral
	float rim = smoothstep(0.78, 0.9, r) * (1.0 - smoothstep(0.9, 1.0, r));
	col = mix(col, foam, rim * (0.6 + 0.4 * arms));
	// the dark eye
	col = mix(deep * 0.4, col, smoothstep(0.04, 0.18, r));
	float alpha = (1.0 - smoothstep(0.88, 1.0, r)) * fade;
	alpha *= 0.55 + 0.45 * smoothstep(0.0, 0.3, r) + rim * 0.3;
	ALBEDO = sketch_output(col * 1.1);
	ALPHA = clamp(alpha, 0.0, 1.0);
}
