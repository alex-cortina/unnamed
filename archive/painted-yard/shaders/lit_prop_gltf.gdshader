shader_type spatial;
// Imported (glTF) props, the level's Meshy walls, pillars and trees: lit as lit_actor_gltf (the model's own UVs,
// colour and normal maps; double sided), but they receive shadows (a wall under the trees is in their shade).
render_mode diffuse_lambert, specular_disabled, fog_disabled, cull_disabled;

#define GLTF
#include "res://shaders/lit.gdshaderinc"
