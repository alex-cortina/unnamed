shader_type spatial;
// Room 1 v2's plants and litter (cards: see-through painted quads from the card atlas): lit like lit_room, both sides
// (the back takes the front's light: GLTF), cut out by the picture's alpha (CUTOUT), tinted per card (TINT).
render_mode diffuse_lambert, specular_disabled, fog_disabled, cull_disabled;

#define GLTF
#define CUTOUT
#define TINT
#include "res://shaders/lit.gdshaderinc"
