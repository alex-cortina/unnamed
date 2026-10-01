shader_type spatial;
// Wanderer C's shoulder mantle: torn, swaying cloth that also lies over the upper arms.
// See wanderer_c_lit.gdshaderinc (SWAY, ARMS, CUTOUT).
render_mode diffuse_lambert, specular_disabled, fog_disabled, shadows_disabled, cull_disabled;

#define SWAY
#define ARMS
#define CUTOUT
#include "res://shaders/wanderer_c_lit.gdshaderinc"
