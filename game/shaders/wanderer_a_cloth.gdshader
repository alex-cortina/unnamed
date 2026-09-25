shader_type spatial;
// Wanderer variant A: hanging cloth (cape, shoulder mantle, tunic flaps). See
// wanderer_a_cloth.gdshaderinc for how it moves and is lit.
render_mode diffuse_lambert, specular_disabled, fog_disabled, shadows_disabled, cull_disabled;

#include "res://shaders/wanderer_a_cloth.gdshaderinc"
