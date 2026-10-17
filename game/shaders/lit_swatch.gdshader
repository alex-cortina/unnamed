shader_type spatial;
// Code-built kit pieces (the Act 1 kit): lit like lit_room (shadows received), painted with their material's seamless
// swatch from three sides (SWATCH in lit.gdshaderinc; Swatches makes the materials from the models' material names).
render_mode diffuse_lambert, specular_disabled, fog_disabled;

#define SWATCH
#include "res://shaders/lit.gdshaderinc"
