shader_type spatial;
// Grass clumps (crossed cards on a MultiMesh, room.gd, with a painted sprite, filtered smoothly): lit as the
// ground (UP_NORMAL), tinted per clump, swaying in the wind and bending away from whoever walks through it (the
// player and the zombies: `pushers`, xyz each one's feet). UV.y is 0 at the root and 1 at the tip.
render_mode diffuse_lambert, specular_disabled, fog_disabled, cull_disabled;

#define CUTOUT
#define SMOOTH
#define UP_NORMAL
#define TINT
#include "res://shaders/lit.gdshaderinc"

uniform float wind = 0.06;            // metres the tips sway
uniform vec4 pushers[8];
uniform int pusher_count = 0;
uniform float push_radius = 0.9;      // metres around each the grass bends
uniform float push_amount = 0.45;     // metres a tip right beside one bends away (at most, however many there are)

void vertex() {
	float w = UV.y * UV.y;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float ph = TIME * 1.6 + wp.x * 0.45 + wp.z * 0.33;
	vec3 off = vec3(sin(ph), 0.0, cos(ph * 0.8 + 1.1)) * wind * w;
	vec2 push = vec2(0.0);
	for (int i = 0; i < pusher_count; i++) {
		vec2 d = wp.xz - pushers[i].xz;
		float k = 1.0 - smoothstep(push_radius * 0.3, push_radius, length(d));
		push += normalize(d + vec2(1e-4, 0.0)) * k;
	}
	float k = min(length(push), 1.0) * w;
	off.xz += normalize(push + vec2(1e-4, 0.0)) * k * push_amount;
	off.y -= k * push_amount * 0.45;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * off;
}
