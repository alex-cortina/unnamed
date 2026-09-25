shader_type spatial;
// Wanderer C's hood: double-sided cloth whose inside stays in shadow, so the hand flame
// never lights up its lining around the face. See wanderer_c_lit.gdshaderinc (LINING).
render_mode diffuse_lambert, specular_disabled, fog_disabled, shadows_disabled, cull_disabled;

#define LINING
#include "res://shaders/wanderer_c_lit.gdshaderinc"
