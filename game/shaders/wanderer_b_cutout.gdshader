shader_type spatial;
// Wanderer B: double-sided cloth with alpha-tested ragged hems that does not sway
// (the two torn trouser layers). No received shadows. See CUTOUT in lit.gdshaderinc.
render_mode diffuse_lambert, specular_disabled, fog_disabled, shadows_disabled, cull_disabled;

#define CUTOUT
#include "res://shaders/lit.gdshaderinc"
