shader_type spatial;
// The room's plain lit material (lit_room), dithered away by its `fade` where it hides the player (see FADE in
// lit.gdshaderinc): the blockout's tall near walls.
render_mode diffuse_lambert, specular_disabled, fog_disabled;

#define FADE
#include "res://shaders/lit.gdshaderinc"
