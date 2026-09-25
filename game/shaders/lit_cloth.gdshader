shader_type spatial;
// Double-sided cloth (hood), no received shadows.
render_mode diffuse_lambert, specular_disabled, fog_disabled, shadows_disabled, cull_disabled;

#include "res://shaders/lit.gdshaderinc"
