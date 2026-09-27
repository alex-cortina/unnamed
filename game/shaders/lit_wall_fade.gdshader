shader_type spatial;
// The near walls' Meshy pieces: lit as lit_prop_gltf (the model's own UVs, colour and normal maps; receiving
// shadows; double sided), and dithered away by their `fade` where they hide the player (see FADE in lit.gdshaderinc).
render_mode diffuse_lambert, specular_disabled, fog_disabled, cull_disabled;

#define GLTF
#define FADE
#include "res://shaders/lit.gdshaderinc"
