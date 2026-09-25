shader_type spatial;
// Wanderer variant D: model B's capes (torn hems cut into the texture's alpha) moving
// like model A's cloth. See wanderer_a_cloth.gdshaderinc.
render_mode diffuse_lambert, specular_disabled, fog_disabled, shadows_disabled, cull_disabled;

#define CUTOUT
#include "res://shaders/wanderer_a_cloth.gdshaderinc"
