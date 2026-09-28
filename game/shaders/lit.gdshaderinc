// Lambert material with hemisphere ambient (MeshLambertMaterial + HemisphereLight).
// Renders linear light; resolve.gdshader tone-maps and fogs it.
//
// Optional features, switched on by defines in the including shader:
//   SWAY    hanging cloth: vertices move by `sway` (model space) scaled by their hang
//           weight in UV2.x (0 at the seam, 1 at the hem), plus a soft ripple. The
//           offset never pushes cloth inward toward the body's axis.
//   CUTOUT  alpha-tested holes from the map's alpha. Alpha scissor stays in the opaque
//           pass, so the surface still renders in linear light before the resolve pass.
//   GLTF    an imported model's material (e.g. the skinned wanderer, model G): UVs in
//           glTF's convention (v down, no flip), the color map filtered smoothly as the
//           model comes, and its tangent-space `normal_map`.
//   UP_NORMAL  lit as if facing straight up, on both sides (grass and ivy cards: they take
//           the light of the ground they stand on, not of their thin faces).
//   FADE    dithered away by the instance's `fade` (0: whole, 1: gone): a 4 x 4 pattern of pixels drops out, more of
//           it the higher `fade` (screen-door transparency: no sorting). Its shadow stays whole. The near walls and
//           their ivy fade where they hide the player (room.gd).
//   LEAF_CALM  calmer foliage (the forest's leaf cards): its glossy highlights pressed down (`leaf_gloss`), and darker
//           further out from the yard (to `leaf_dark` over `leaf_reach` metres past `leaf_edge`), so the eye goes to the
//           yard. `leaf_blur` (a mipmap bias) can soften it too; off: the user preferred the leaves sharp.
//   KEEP_OUT  cut away inside `keep_out` (xz: min x, min z, max x, max z) below `keep_out_top` (the trees: none of
//           them inside the yard's walls, below their tops, so no crown or branch cuts through a wall).
//   CARD_NORMAL  lit as if facing `card_normal` (world space, set in the shader's vertex(); on both sides): leaf
//           cards take the light of the crown they cover, not of their own faces (forest.gd).
//   SMOOTH  the color map filtered smoothly (painted textures, not the chunky pixel ones)
//   PAVING  a floor of slabs laid in world space (the map repeats every 1 / map_repeat metres, whatever the mesh),
//           in and around `rects` (xz: min x, min z, max x, max z): whole slabs (`slab_map`, from slab_map.py: each
//           pixel's slab's centre, a random number, and how far in from its edge the pixel is) are kept or dropped,
//           thinning out over `breakup` metres about the rects' edges (a few stray slabs outside them, a few holes
//           well inside), each tinted a little differently (the prison yard's paths). room.gd's _paving_at repeats
//           it, for the grass.
//   TINT    multiplied by the vertex / instance color (COLOR; a MultiMesh's per-instance tint).
#include "res://shaders/common.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);
uniform bool use_map = false;
#ifdef GLTF
uniform sampler2D map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_normal_map = false;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float normal_depth = 1.0;
#elif defined(SMOOTH)
uniform sampler2D map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
#else
uniform sampler2D map : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
#endif
uniform vec2 map_repeat = vec2(1.0);
uniform vec3 emissive : source_color = vec3(0.0);

#ifdef SWAY
uniform vec3 sway = vec3(0.0);
uniform float ripple = 0.0;

void vertex() {
	float w = UV2.x;
	vec3 off = sway * (w * w);
	float ph = TIME * 2.7 + UV.x * 19.0;
	off.xz += ripple * w * 0.035 * vec2(sin(ph), cos(ph * 0.83 + 1.3));
	vec2 out_dir = normalize(VERTEX.xz + vec2(0.0, 1e-4));
	off.xz -= min(dot(off.xz, out_dir), 0.0) * out_dir;
	VERTEX += off;
}
#endif

#ifdef CUTOUT
uniform float cutout = 0.5;
#endif

#ifdef CARD_NORMAL
varying vec3 card_normal;
#endif

#ifdef KEEP_OUT
uniform vec4 keep_out = vec4(0.0);
uniform float keep_out_top = -1000.0;
#endif

#ifdef LEAF_CALM
uniform float leaf_blur = 0.0;
uniform float leaf_gloss = 0.35;
uniform float leaf_edge = 9.6;
uniform float leaf_reach = 5.0;
uniform float leaf_dark = 0.3;
#endif

#ifdef FADE
instance uniform float fade = 0.0;

// A 4 x 4 ordered-dither threshold for a pixel, 1/32 to 31/32
float fade_threshold(vec2 pixel) {
	const float order[16] = { 0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0 };
	ivec2 q = ivec2(mod(floor(pixel), 4.0));
	return (order[q.x + q.y * 4] + 0.5) / 16.0;
}
#endif

#ifdef PAVING
uniform vec4 rects[4];
uniform int rect_count = 0;
uniform sampler2D slab_map : filter_nearest, repeat_enable;
uniform float breakup = 0.9;
uniform float edge_keep = 0.62;  // the share of slabs kept right on the rects' edges
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// How far inside the paving a point is (metres; negative outside)
float paving_inside(vec2 p) {
	float best = -1e3;
	for (int k = 0; k < rect_count; k++) {
		vec4 r = rects[k];
		best = max(best, min(min(p.x - r.x, r.z - p.x), min(p.y - r.y, r.w - p.y)));
	}
	return best;
}
#endif

void fragment() {
#ifdef KEEP_OUT
	vec3 kw = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (kw.y < keep_out_top && kw.x > keep_out.x && kw.x < keep_out.z && kw.z > keep_out.y && kw.z < keep_out.w) {
		discard;
	}
#endif
#ifdef FADE
	if (!IN_SHADOW_PASS && fade > fade_threshold(FRAGCOORD.xy)) {
		discard;
	}
#endif
#ifdef UP_NORMAL
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
#endif
#ifdef CARD_NORMAL
	NORMAL = normalize((VIEW_MATRIX * vec4(card_normal, 0.0)).xyz);
#endif
	vec4 c = albedo;
#ifdef TINT
	c *= COLOR;
#endif
	if (use_map) {
		vec2 t = UV * map_repeat;
#ifdef PAVING
		t = world_pos.xz * map_repeat;
#endif
#ifdef GLTF
		c *= texture(map, t);
#elif defined(LEAF_CALM)
		c *= texture(map, vec2(t.x, 1.0 - t.y), leaf_blur);
#else
		c *= texture(map, vec2(t.x, 1.0 - t.y));  // UVs are in Three's convention (v up)
#endif
	}
#ifdef LEAF_CALM
	float luma = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	c.rgb *= 1.0 - leaf_gloss * smoothstep(0.3, 0.75, luma);
	vec3 leaf_at = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float leaf_out = max(max(abs(leaf_at.x), abs(leaf_at.z)) - leaf_edge, 0.0);
	c.rgb *= mix(1.0, leaf_dark, smoothstep(0.0, leaf_reach, leaf_out));
#endif
#ifdef GLTF
	if (use_normal_map) {
		NORMAL_MAP = texture(normal_map, UV * map_repeat).rgb;
		NORMAL_MAP_DEPTH = normal_depth;
	}
#endif
	ALBEDO = c.rgb;
#ifdef CUTOUT
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = cutout;
#endif
#ifdef PAVING
	vec2 tp = world_pos.xz * map_repeat;
	vec4 slab = texture(slab_map, vec2(tp.x, 1.0 - tp.y));
	vec2 tile = floor(tp);
	vec2 centre = (tile + slab.rg * (255.0 / 170.0) - 0.25) / map_repeat;
	float r = fract(slab.b + fract(tile.x * 0.6180339 + tile.y * 0.4142136));
	float vary = 0.2 * sin(centre.x * 1.1 + 0.5) * sin(centre.y * 0.8 + 1.9) + 0.1 * sin(centre.x * 2.7 + centre.y * 1.9);
	float keep = clamp(edge_keep + (paving_inside(centre) + vary) / breakup, 0.0, 0.96);
	ALPHA = keep > r ? 1.0 : 0.0;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALBEDO *= (0.84 + 0.26 * fract(r * 13.7)) * mix(vec3(1.0), vec3(1.05, 1.0, 0.9), fract(r * 7.3));
#endif
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.0;
	EMISSION = emissive;
	vec3 world_n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	IRRADIANCE = vec4(hemisphere(world_n) / PI, 1.0);
}
