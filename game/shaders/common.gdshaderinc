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
const float FOG_DENSITY = 0.04;
const vec3 FOG_SRGB = vec3(10.0, 10.0, 14.0) / 255.0;  // 0x0a0a0e

// HemisphereLight(0x5a6684, 0x14110e, 1.0), linear
const vec3 HEMI_SKY = vec3(0.10224, 0.13287, 0.23074);
const vec3 HEMI_GROUND = vec3(0.00699, 0.00561, 0.00439);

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

// FogExp2 applied to an already encoded color, by view depth.
vec3 sketch_fog(vec3 srgb, float view_depth) {
	float d = FOG_DENSITY * view_depth;
	return mix(srgb, FOG_SRGB, 1.0 - exp(-d * d));
}

vec3 hemisphere(vec3 world_normal) {
	return mix(HEMI_GROUND, HEMI_SKY, 0.5 * world_normal.y + 0.5);
}
