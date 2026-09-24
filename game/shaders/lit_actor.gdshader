shader_type spatial;
// Actors and props do not receive shadows (receiveShadow false in the sketch).
render_mode diffuse_lambert, specular_disabled, fog_disabled, shadows_disabled;

#include "res://shaders/lit.gdshaderinc"
