shader_type spatial;
// The forest's Meshy oaks (trunk, branches, the crowns' dark cores): lit as lit_prop_gltf (the model's own UVs,
// colour and normal maps; receiving shadows; double sided), and cut away inside the yard's walls below their tops
// (KEEP_OUT), so no crown or branch cuts through a wall.
render_mode diffuse_lambert, specular_disabled, fog_disabled, cull_disabled;

#define GLTF
#define KEEP_OUT
#include "res://shaders/lit.gdshaderinc"
