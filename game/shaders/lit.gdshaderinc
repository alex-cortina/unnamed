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
//   LIMB_PUSH  cloth kept off the body's limbs (the wanderer's cloak, 2026-10-16: the user's "arms clipping out of the
//           cape"): every point of it inside one of `limb_count` capsules (model space: `limb_a` one end and the radius
//           in w, `limb_b` the other end) goes straight out, into a band LIMB_BAND thick at that capsule's surface. A
//           point inside goes out toward the nearest surface, so cloth that a limb moves into rides on the limb; one
//           just outside stays (no seam). In the band the points keep their order (how far out each was), so the
//           cloak's two layers stay apart: pushed onto one surface, they flickered against each other (dark specks).
//   SMOOTH  the color map filtered smoothly (painted textures, not the chunky pixel ones)
//   SWATCH  a code-built model's material (the Act 1 kit, 2026-10-11): no UVs, no baked texture, only its material's
//           name; the `map` is that material's seamless hand-painted swatch (Swatches), laid over the model from its
//           three sides in its own space (triplanar: each face takes the side it faces most, blended at the edges), one
//           swatch every 1 / map_repeat metres, so it sticks to the model as it moves, whatever its shape. The swatch
//           runs along the model's x on its front and back, along z on its sides, and along x on its top.
//   PAVING  a floor of slabs laid in world space (the map repeats every 1 / map_repeat metres, whatever the mesh),
//           in and around `rects` (xz: min x, min z, max x, max z): whole slabs (`slab_map`, from slab_map.py: each
//           pixel's slab's centre, a random number, and how far in from its edge the pixel is) are kept or dropped,
//           thinning out over `breakup` metres about the rects' edges (a few stray slabs outside them, a few holes
//           well inside), each tinted a little differently (the prison yard's paths). room.gd's _paving_at repeats
//           it, for the grass.
//   TINT    multiplied by the vertex / instance color (COLOR; a MultiMesh's per-instance tint).
//   WET     soaked by the instance's `wet` (0: dry, 1: soaked; a zombie Tidal Blade has hit): darker and a little
//           bluer, with a cool sheen on its rims and on the faces turned up to the sky (no real specular: lit stays
//           Lambert).
//   FROST   chilled by the instance's `chill` (0: none, 1: chilled; a zombie the cold has hit): patches of pale blue
//           frost over the model (in its UVs, so they stay on the body as it moves), thickest at its rims and on
//           the faces turned up, with tiny crystals twinkling in them.
//   BURN    burning by the instance's `burn` (0: none, 1: burning; a zombie the fire has hit): patches of the model
//           charred dark (in its UVs), with cracks of glowing embers in them that flicker, and a warm glow on its rims.
//   STONE   turned to stone by the instance's `stone` (0: flesh, 1: stone; the player in Diamond Form's dash): rough
//           grey rock (keeping the model's own shading, so its shape still reads), with diamond crystals set in it,
//           pale and clear, that flash as they catch the eye.
//   WATER_FORM  turned to water by the instance's `water_form` (0: flesh, 1: water; the player in Water Form's
//           dash): deep blue (keeping the model's own shading), with bright ripples flowing over it and a wet shine
//           on its rims.
//   SPIRIT  a spirit by the instance's `spirit` (0: flesh, 1: spirit; the player in Spirit Form's dash): the solid
//           body is gone at 1 (its shadow stays whole), where spirit_ghost.gdshader (laid over it) draws him smoothly
//           see-through instead; on the way in and out it stays whole, tinted faint green, the ghost fading over it
//           (no dither: the user saw its grid).
//   SERAPH  gilded by the instance's `seraph` (0: flesh, 1: seraph; the player in Seraph Form's dash): glowing gold
//           (keeping the model's own shading), brightest at its rims and where it faces up, as if lit from within.
#include "res://shaders/common.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);
uniform bool use_map = false;
#ifdef GLTF
uniform sampler2D map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_normal_map = false;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float normal_depth = 1.0;
#elif defined(SMOOTH) || defined(SWATCH)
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

#ifdef SWATCH
varying vec3 swatch_pos;
varying vec3 swatch_normal;

void vertex() {
	swatch_pos = VERTEX;
	swatch_normal = NORMAL;
}

uniform bool swatch_turn = false;  // (the swatch a quarter turn on the sides: a barrel's upright staves)

vec4 swatch(vec3 p, vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	if (swatch_turn) {
		vec4 side_t = texture(map, vec2(-p.y, p.z) * map_repeat);
		vec4 top_t = texture(map, vec2(p.x, p.z) * map_repeat);
		vec4 front_t = texture(map, vec2(-p.y, p.x) * map_repeat);
		return side_t * w.x + top_t * w.y + front_t * w.z;
	}
	vec4 side = texture(map, vec2(p.z, -p.y) * map_repeat);   // (faces looking along x)
	vec4 top = texture(map, vec2(p.x, p.z) * map_repeat);     // (faces looking up or down)
	vec4 front = texture(map, vec2(p.x, -p.y) * map_repeat);  // (faces looking along z)
	return side * w.x + top * w.y + front * w.z;
}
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

#ifdef WET
instance uniform float wet = 0.0;
#endif

#ifdef FROST
instance uniform float chill = 0.0;
#endif

#ifdef BURN
instance uniform float burn = 0.0;
#endif

#ifdef STONE
instance uniform float stone = 0.0;
#endif

#ifdef WATER_FORM
instance uniform float water_form = 0.0;
#endif

#ifdef SPIRIT
instance uniform float spirit = 0.0;
#endif

#ifdef SERAPH
instance uniform float seraph = 0.0;
#endif

#if defined(FROST) || defined(BURN) || defined(STONE) || defined(WATER_FORM)
float fx_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float fx_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(fx_hash(i), fx_hash(i + vec2(1.0, 0.0)), u.x),
		mix(fx_hash(i + vec2(0.0, 1.0)), fx_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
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

#ifdef LIMB_PUSH
uniform vec4 limb_a[8];
uniform vec4 limb_b[8];
uniform int limb_count = 0;
const float LIMB_BAND = 0.012;

void vertex() {
	vec3 p = VERTEX;
	for (int k = 0; k < limb_count; k++) {
		vec3 a = limb_a[k].xyz;
		vec3 ab = limb_b[k].xyz - a;
		float r = limb_a[k].w;
		vec3 c = a + ab * clamp(dot(p - a, ab) / max(dot(ab, ab), 1e-6), 0.0, 1.0);
		vec3 d = p - c;
		float len = length(d);
		if (len < r) {
			p = c + (len > 1e-4 ? d / len : NORMAL) * (r - LIMB_BAND * (1.0 - len / r));
		}
	}
	VERTEX = p;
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
#ifdef SPIRIT
	if (!IN_SHADOW_PASS && spirit >= 0.999) {  // (gone at full spirit: spirit_ghost draws him; no dither on the way)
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
#ifdef SWATCH
	if (use_map) {
		c *= swatch(swatch_pos, normalize(swatch_normal));
	}
#else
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
#endif
#ifdef LEAF_CALM
	float luma = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	c.rgb *= 1.0 - leaf_gloss * smoothstep(0.3, 0.75, luma);
	vec3 leaf_at = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float leaf_out = max(max(abs(leaf_at.x), abs(leaf_at.z)) - leaf_edge, 0.0);
	c.rgb *= mix(1.0, leaf_dark, smoothstep(0.0, leaf_reach, leaf_out));
#endif
#ifdef GLTF
	// Cloth is one layer of faces, drawn on both sides. The engine turns the normal round on a face seen from its
	// back, so the back of every small fold was lit as if it faced away: dark specks on the cloak under the hood while
	// he runs (measured 2026-10-03). Both sides take the front's light.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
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
#ifdef WET
	if (wet > 0.0) {
		ALBEDO *= mix(vec3(1.0), vec3(0.74, 0.77, 0.84), wet);
		float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 4.0);
		float sky = smoothstep(0.35, 0.95, world_n.y);
		EMISSION += wet * vec3(0.05, 0.07, 0.1) * (rim * 0.6 + sky * 0.4);
	}
#endif
#ifdef FROST
	if (chill > 0.0) {
		vec2 fp = UV * 36.0;
		float n = fx_noise(fp) * 0.6 + fx_noise(fp * 2.6) * 0.3 + fx_noise(fp * 7.0) * 0.1;
		float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
		float up = smoothstep(0.2, 0.9, world_n.y);
		// more of it the more chilled (a fading chill thins the patches before they go)
		// (the user found it hard to read: thick patches, a cold tint between them, a bright icy rim)
		float frost = smoothstep(0.5, 0.68, n + 0.35 * edge + 0.2 * up - 0.35 * (1.0 - chill)) * chill;
		ALBEDO = mix(ALBEDO, ALBEDO * vec3(0.7, 0.85, 1.05), chill * 0.6);
		ALBEDO = mix(ALBEDO, vec3(0.74, 0.87, 0.96), frost * 0.85);
		vec2 cell = floor(fp * 4.0);
		float h = fx_hash(cell);
		float twinkle = step(0.9, h) * pow(max(0.0, sin(TIME * (2.0 + 4.0 * h) + h * 40.0)), 8.0);
		float spark = twinkle * (1.0 - smoothstep(0.0, 0.35, length(fract(fp * 4.0) - 0.5)));
		EMISSION += frost * (vec3(0.6, 0.8, 1.0) * spark) + chill * vec3(0.12, 0.22, 0.32) * edge;
	}
#endif
#ifdef BURN
	if (burn > 0.0) {
		vec2 bp = UV * 30.0;
		float n = fx_noise(bp) * 0.6 + fx_noise(bp * 2.4) * 0.3 + fx_noise(bp * 6.0) * 0.1;
		// charred patches, more of them the hotter (a dying burn shrinks them before they go)
		float char_ = smoothstep(0.5, 0.68, n - 0.3 * (1.0 - burn)) * burn;
		ALBEDO *= mix(1.0, 0.25, char_);
		// embers: thin ridges inside the char, flickering
		float ridge = 1.0 - abs(fx_noise(bp * 1.7 + vec2(0.0, TIME * 0.3)) * 2.0 - 1.0);
		float flicker = 0.65 + 0.35 * fx_noise(vec2(TIME * 7.0, n * 9.0));
		float embers = pow(ridge, 7.0) * char_ * flicker;
		float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);
		EMISSION += vec3(2.4, 0.8, 0.12) * embers + vec3(0.35, 0.1, 0.02) * rim * burn;
	}
#endif
#ifdef STONE
	if (stone > 0.0) {
		vec2 sp = UV * 24.0;
		float n = fx_noise(sp) * 0.55 + fx_noise(sp * 2.8) * 0.3 + fx_noise(sp * 8.0) * 0.15;
		float luma = dot(ALBEDO, vec3(0.3, 0.59, 0.11));
		vec3 rock = mix(vec3(0.2, 0.22, 0.25), vec3(0.5, 0.53, 0.57), n) * (0.6 + 0.8 * luma);
		// diamonds: many cells of a grid, each a clear crystal cut in four facets (each its own shade), whose glint
		// flashes as the eye passes it and, besides, twinkles on its own now and then
		vec2 cell = floor(sp * 0.45);
		float h = fx_hash(cell);
		vec2 in_cell = fract(sp * 0.45) - 0.5;
		float diamond = max(abs(in_cell.x + in_cell.y), abs(in_cell.x - in_cell.y));
		float gem = step(0.5, h) * (1.0 - smoothstep(0.3, 0.38, diamond));
		float cut = 0.75 + 0.25 * sign(in_cell.x) * sign(in_cell.y) + 0.2 * (1.0 - diamond / 0.38);  // facets, brightest at the point
		vec3 facet = normalize(vec3(fx_hash(cell + 3.1) - 0.5, fx_hash(cell + 7.7) - 0.5, 0.7));
		float flash = pow(max(0.0, dot(facet, normalize(VIEW + 0.3 * NORMAL))), 10.0);
		float twinkle = pow(max(0.0, sin(TIME * (3.0 + 5.0 * h) + h * 50.0)), 16.0);
		ALBEDO = mix(ALBEDO, mix(rock, vec3(0.78, 0.88, 0.96) * cut, gem), stone);
		float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);
		EMISSION += stone * (gem * (vec3(0.22, 0.3, 0.4) * cut + vec3(1.8, 2.1, 2.5) * max(flash, twinkle))
			+ vec3(0.12, 0.15, 0.2) * rim);
	}
#endif
#ifdef WATER_FORM
	if (water_form > 0.0) {
		float luma = dot(ALBEDO, vec3(0.3, 0.59, 0.11));
		vec2 wp = vec2(UV.x * 18.0, UV.y * 12.0 - TIME * 1.8);
		float n = fx_noise(wp) * 0.65 + fx_noise(wp * 2.3 + vec2(TIME * 0.5, 0.0)) * 0.35;
		float ripple = smoothstep(0.58, 0.78, n);
		float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.5);
		ALBEDO = mix(ALBEDO, vec3(0.02, 0.1, 0.3) * (0.6 + 0.8 * luma), water_form);
		EMISSION += water_form * (vec3(0.01, 0.04, 0.1) + vec3(0.3, 0.55, 0.85) * ripple + vec3(0.15, 0.3, 0.5) * rim);
	}
#endif
#ifdef SERAPH
	if (seraph > 0.0) {
		float luma = dot(ALBEDO, vec3(0.3, 0.59, 0.11));
		float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.5);
		float up = smoothstep(0.0, 1.0, world_n.y);
		ALBEDO = mix(ALBEDO, vec3(0.75, 0.55, 0.22) * (0.5 + luma), seraph);
		EMISSION += seraph * (vec3(0.12, 0.08, 0.02) + vec3(0.9, 0.65, 0.25) * rim + vec3(0.2, 0.14, 0.05) * up);
	}
#endif
#ifdef SPIRIT
	if (spirit > 0.0) {
		float luma = dot(ALBEDO, vec3(0.3, 0.59, 0.11));
		float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
		ALBEDO = mix(ALBEDO, vec3(0.3, 0.6, 0.3) * (0.5 + luma), spirit * 0.7);
		EMISSION += spirit * (vec3(0.05, 0.16, 0.06) + vec3(0.25, 0.75, 0.3) * rim);
	}
#endif
}
