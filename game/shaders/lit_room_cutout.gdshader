shader_type spatial;
// The room's lit material with alpha-tested holes, seen from both sides (ivy, moss and path cards).
render_mode diffuse_lambert, specular_disabled, fog_disabled, cull_disabled;

#define CUTOUT
#define UP_NORMAL
#include "res://shaders/lit.gdshaderinc"
