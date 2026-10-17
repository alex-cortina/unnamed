shader_type spatial;
// Room 1 v2's built pieces (models/room1-v2/build_room.py): lit like lit_room (shadows received); each vertex's own
// colour (its stone's shade, moss, dirt, shade in hidden corners: TINT) times a painted detail map laid on from three
// sides (SWATCH). See lit.gdshaderinc.
render_mode diffuse_lambert, specular_disabled, fog_disabled;

#define SWATCH
#define TINT
#include "res://shaders/lit.gdshaderinc"
