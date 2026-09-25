shader_type spatial;
// Wanderer C's torn, swaying cloth (cape, tunic, trousers): double-sided, alpha-tested
// torn edges, no received shadows. See wanderer_c_lit.gdshaderinc.
render_mode diffuse_lambert, specular_disabled, fog_disabled, shadows_disabled, cull_disabled;

#define SWAY
#define CUTOUT
#include "res://shaders/wanderer_c_lit.gdshaderinc"
