shader_type spatial;
// Torn, swaying cloth (cape, tunic): double-sided, with alpha-tested holes and ragged
// hems, no received shadows. See the SWAY and CUTOUT notes in lit.gdshaderinc.
render_mode diffuse_lambert, specular_disabled, fog_disabled, shadows_disabled, cull_disabled;

#define SWAY
#define CUTOUT
#include "res://shaders/lit.gdshaderinc"
