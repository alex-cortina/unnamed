shader_type spatial;
// The forest's leaf cards (forest.gd: MultiMeshes of painted leaf sprites, filtered smoothly): lit as the crown they
// cover (CARD_NORMAL: each card's crown normal, world space, in its instance custom data as 0..1), tinted per card
// (TINT), calmer (LEAF_CALM: less glossy, darker away from the yard), and swaying in the wind, each card as
// a whole, a little more at its top.
render_mode diffuse_lambert, specular_disabled, fog_disabled, cull_disabled;

#define CUTOUT
#define SMOOTH
#define TINT
#define CARD_NORMAL
#define LEAF_CALM
#include "res://shaders/lit.gdshaderinc"

uniform float wind = 0.05;  // metres a card sways

void vertex() {
	card_normal = normalize(INSTANCE_CUSTOM.xyz * 2.0 - 1.0);
	vec3 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float ph = TIME * 1.3 + at.x * 0.37 + at.z * 0.29 + at.y * 0.5;
	vec3 off = vec3(sin(ph), 0.4 * sin(ph * 1.7), cos(ph * 0.8 + 1.1)) * wind * (0.6 + 0.4 * UV.y);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * off;
}
