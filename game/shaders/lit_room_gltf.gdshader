shader_type spatial;
// Imported (glTF) room pieces, e.g. the forest-prison wall section (Meshy): lit like lit_room (shadows received), with
// the model's own UVs (v down, not Three's v up), color map and normal map. See GLTF in lit.gdshaderinc.
render_mode diffuse_lambert, specular_disabled, fog_disabled;

#define GLTF
#include "res://shaders/lit.gdshaderinc"
