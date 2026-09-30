shader_type spatial;
render_mode diffuse_lambert, specular_disabled, fog_disabled, cull_disabled;

#define FADE
#include "res://shaders/cell_block_surface.gdshaderinc"
