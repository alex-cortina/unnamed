shader_type spatial;
// The room's lit material with a smoothly filtered, painted texture (the prison yard's ground).
render_mode diffuse_lambert, specular_disabled, fog_disabled;

#define SMOOTH
#include "res://shaders/lit.gdshaderinc"
