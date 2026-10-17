shader_type spatial;
// The wanderer's cloak (its own piece, wanderer_i_cloak.glb): lit as lit_actor_gltf, and kept off his limbs as it is
// drawn: every point of it inside one of his limb capsules goes out to that capsule's surface (LIMB_PUSH in
// lit.gdshaderinc; WandererCape.add_limb_push sets the capsules each frame).
render_mode diffuse_lambert, specular_disabled, fog_disabled, shadows_disabled, cull_disabled;

#define GLTF
#define WET
#define FROST
#define BURN
#define STONE
#define WATER_FORM
#define SPIRIT
#define SERAPH
#define LIMB_PUSH
#include "res://shaders/lit.gdshaderinc"
