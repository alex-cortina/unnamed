// Wanderer variant A: hanging cloth (cape, shoulder mantle, tunic flaps). Double-sided,
// no received shadows, lit like lit.gdshaderinc (Lambert + hemisphere ambient in linear
// light; resolve.gdshader tone-maps and fogs it). Vertex motion, in this order:
//   bones  the cloth follows two joints in part (mantle: the shoulders; flaps: the
//          thighs). COLOR.r and COLOR.g weight each vertex to bone a and bone b.
//   sway   as SWAY in lit.gdshaderinc: `sway` scaled by the hang weight in UV2.x, plus
//          a soft ripple; it never pushes cloth inward toward the body's axis.
//   legs   the cape is pushed out of capsules around the legs (weight in COLOR.b).
// The inside of the cloth is drawn a little darker (`backside`).
//
// Optional, switched on by a define in the including shader:
//   CUTOUT  alpha-tested holes and ragged hems from the map's alpha (as in lit.gdshaderinc).
#include "res://shaders/common.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);
uniform bool use_map = false;
uniform sampler2D map : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec2 map_repeat = vec2(1.0);
uniform vec3 emissive : source_color = vec3(0.0);
uniform float backside = 0.72;

uniform vec3 sway = vec3(0.0);
uniform float ripple = 0.0;

uniform vec3 pivot_a = vec3(0.0);
uniform mat3 bone_a = mat3(1.0);
uniform vec3 pivot_b = vec3(0.0);
uniform mat3 bone_b = mat3(1.0);

uniform bool push_legs = false;
uniform vec3 leg_a0 = vec3(0.0);
uniform vec3 leg_a1 = vec3(0.0);
uniform vec3 leg_a2 = vec3(0.0);
uniform vec3 leg_b0 = vec3(0.0);
uniform vec3 leg_b1 = vec3(0.0);
uniform vec3 leg_b2 = vec3(0.0);
uniform vec2 leg_radius = vec2(0.13, 0.09);  // thigh, shin

#ifdef CUTOUT
uniform float cutout = 0.5;
#endif

vec3 push_capsule(vec3 p, vec3 a, vec3 b, float r) {
	vec3 ab = b - a;
	float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 1e-6), 0.0, 1.0);
	vec3 q = a + ab * t;
	vec3 d = p - q;
	float len = length(d);
	if (len < r && len > 1e-5) {
		p = q + d * (r / len);
	}
	return p;
}

void vertex() {
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	float wa = COLOR.r;
	float wb = COLOR.g;
	v += (pivot_a + bone_a * (v - pivot_a) - v) * wa + (pivot_b + bone_b * (v - pivot_b) - v) * wb;
	n = normalize(n + (bone_a * n - n) * wa + (bone_b * n - n) * wb);

	float w = UV2.x;
	vec3 off = sway * (w * w);
	float ph = TIME * 2.7 + UV.x * 19.0;
	off.xz += ripple * w * 0.035 * vec2(sin(ph), cos(ph * 0.83 + 1.3));
	vec2 out_dir = normalize(v.xz + vec2(0.0, 1e-4));
	off.xz -= min(dot(off.xz, out_dir), 0.0) * out_dir;
	v += off;

	if (push_legs && COLOR.b > 0.0) {
		vec3 p = v;
		p = push_capsule(p, leg_a0, leg_a1, leg_radius.x);
		p = push_capsule(p, leg_a1, leg_a2, leg_radius.y);
		p = push_capsule(p, leg_b0, leg_b1, leg_radius.x);
		p = push_capsule(p, leg_b1, leg_b2, leg_radius.y);
		v = mix(v, p, COLOR.b);
	}
	VERTEX = v;
	NORMAL = n;
}

void fragment() {
	vec4 c = albedo;
	if (use_map) {
		vec2 t = UV * map_repeat;  // UVs are in Three's convention (v up)
		c *= texture(map, vec2(t.x, 1.0 - t.y));
	}
	if (!FRONT_FACING) {
		c.rgb *= backside;
	}
	ALBEDO = c.rgb;
#ifdef CUTOUT
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = cutout;
#endif
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.0;
	EMISSION = emissive;
	vec3 world_n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	IRRADIANCE = vec4(hemisphere(world_n) / PI, 1.0);
}
