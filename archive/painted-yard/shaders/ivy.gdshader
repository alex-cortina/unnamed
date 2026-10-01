shader_type spatial;
// Ivy hanging on the walls (room.gd: cards of painted ivy sprites, filtered smoothly, flat on the walls' faces): lit
// as the wall face they lie on, their loose strands swaying a little, dithered away with the near walls (FADE).
render_mode diffuse_lambert, specular_disabled, fog_disabled, cull_disabled;

#define CUTOUT
#define SMOOTH
#define FADE
#include "res://shaders/lit.gdshaderinc"

uniform float wind = 0.035;  // metres the lowest strands sway

void vertex() {
	float w = 1.0 - UV.y;  // (0 at the top, where it hangs from; 1 at the strands' ends)
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float ph = TIME * 1.1 + at.x * 0.6 + at.z * 0.6;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * vec3(sin(ph), 0.0, cos(ph * 0.9)) * wind * w * w;
}
