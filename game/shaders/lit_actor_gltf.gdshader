shader_type spatial;
// Imported (glTF) actors, e.g. the skinned wanderer (model G): lit like lit_actor
// (no received shadows), with the model's own UVs, color map and normal map. Double
// sided, so open cloth edges never show a hole. See GLTF in lit.gdshaderinc.
render_mode diffuse_lambert, specular_disabled, fog_disabled, shadows_disabled, cull_disabled;

#define GLTF
#define WET
#define FROST
#define BURN
#define STONE
#define WATER_FORM
#define SPIRIT
#define SERAPH
#include "res://shaders/lit.gdshaderinc"
