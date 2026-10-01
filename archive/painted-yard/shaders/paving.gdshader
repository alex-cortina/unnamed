shader_type spatial;
// The prison yard's flagstone paths: a painted texture laid in world space, only over the path rectangles, their edges
// ragged (see PAVING in lit.gdshaderinc).
render_mode diffuse_lambert, specular_disabled, fog_disabled;

#define SMOOTH
#define PAVING
#include "res://shaders/lit.gdshaderinc"
