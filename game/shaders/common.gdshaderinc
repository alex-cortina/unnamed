// How the web sketch turns light into pixels, reproduced exactly.
//
// The sketch (Three.js, no post-processing) tone-maps every fragment on its own
// (ACESFilmic, exposure 1.05), encodes it to sRGB, mixes in FogExp2 there, and then
// blends it straight into the sRGB framebuffer. To get the same pixels, the 3D view
// keeps sRGB-encoded values in its buffer: lit opaque surfaces render in linear light
// and are converted once by resolve.gdshader; everything drawn after that (effects,
// mist, decals) outputs finished sRGB values itself, so the GPU blends them in the
// same space the sketch does. See main.gd for the viewport setup.

const float THREE_EXPOSURE = 1.05 / 0.6;

// The stage's atmosphere: global uniforms (declared in project.godot, whose defaults
// are the dungeon's; each stage sets its own in Stage.set_atmosphere, see stage.gd).
//   fog_srgb, fog_density  FogExp2 color (sRGB) and density; the dungeon's is 0x0a0a0e, 0.04
//   sky_srgb               background color straight up; empty pixels fade from fog_srgb
//                          at the horizon to this (the dungeon's equals fog_srgb)
//   hemi_sky, hemi_ground  HemisphereLight colors, linear; the dungeon's is
//                          HemisphereLight(0x5a6684, 0x14110e, 1.0)
// And one set by the game camera (CameraRig), not by the stage:
//   fog_depth_remap        the depth fog is measured at: view depth * x + y. (1, 0) for a
//                          perspective camera; the orthographic camera sits at an arbitrary
//                          distance, so it pins its focus point to the old camera's depth
global uniform vec3 fog_srgb;
global uniform float fog_density;
global uniform vec3 sky_srgb;
global uniform vec3 hemi_sky;
global uniform vec3 hemi_ground;
global uniform vec2 fog_depth_remap;

const mat3 ACES_IN = mat3(
	vec3(0.59719, 0.07600, 0.02840),
	vec3(0.35458, 0.90834, 0.13383),
	vec3(0.04823, 0.01566, 0.83777));
const mat3 ACES_OUT = mat3(
	vec3(1.60475, -0.10208, -0.00327),
	vec3(-0.53108, 1.10813, -0.07276),
	vec3(-0.07367, -0.00605, 1.07602));

vec3 aces_fit(vec3 v) {
	vec3 a = v * (v + 0.0245786) - 0.000090537;
	vec3 b = v * (0.983729 * v + 0.4329510) + 0.238081;
	return a / b;
}

// Three's ACESFilmicToneMapping followed by its sRGB encoding.
vec3 sketch_output(vec3 c) {
	vec3 t = clamp(ACES_OUT * aces_fit(ACES_IN * (c * THREE_EXPOSURE)), 0.0, 1.0);
	return mix(pow(t, vec3(0.41666)) * 1.055 - 0.055, t * 12.92, vec3(lessThanEqual(t, vec3(0.0031308))));
}

// FogExp2 applied to an already encoded color, by view depth (see fog_depth_remap).
vec3 sketch_fog(vec3 srgb, float view_depth) {
	float d = fog_density * max(view_depth * fog_depth_remap.x + fog_depth_remap.y, 0.0);
	return mix(srgb, fog_srgb, 1.0 - exp(-d * d));
}

vec3 hemisphere(vec3 world_normal) {
	return mix(hemi_ground, hemi_sky, 0.5 * world_normal.y + 0.5);
}
