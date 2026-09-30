shader_type canvas_item;
// The player's health bar (health_bar.gd): a rounded glass tube in a thin, see-through iron frame, filled up to `fill` with red,
// cloudy liquid that slowly churns (domain-warped gradient noise), darker toward its bottom, a glowing red line where
// it ends (its meniscus); past it, the part just lost (`trail`, draining after a hit) pale, then dark smoky glass; a
// soft glass shine along its top. Only the liquid is solid: the frame is faint, the empty glass and the part lost very
// faint (frame_alpha, empty_alpha, lost_alpha: the user's call). Everything in pixels of `size`, so it keeps its look at any size.

uniform float fill : hint_range(0.0, 1.0) = 1.0;
uniform float trail : hint_range(0.0, 1.0) = 1.0;
uniform vec2 size = vec2(320.0, 30.0);  // pixels
uniform float border = 4.0;              // pixels of iron frame
uniform float flash = 0.0;               // 0..1: a hit just landed (the liquid brightens, then settles)
uniform float frame_alpha = 0.75;       // the iron frame: dark, a little see-through
uniform float empty_alpha = 0.14;       // the empty glass: very faint
uniform float lost_alpha = 0.4;         // the part just lost: faint, but still there to read
uniform bool mirror = false;             // filled from the right edge (the mana bar, bottom right)
// the liquid's colours: its depths, its body, its bright swirls, its meniscus (red: health; the mana bar's blue)
uniform vec3 deep_col = vec3(0.06, 0.004, 0.01);
uniform vec3 body_col = vec3(0.6, 0.035, 0.03);
uniform vec3 hot_col = vec3(0.95, 0.2, 0.12);
uniform vec3 edge_col = vec3(1.0, 0.22, 0.12);
uniform vec3 lost_col = vec3(0.62, 0.45, 0.4);

vec2 grad(vec2 i) {
	float a = fract(sin(dot(i, vec2(127.1, 311.7))) * 43758.5453) * 6.2831853;
	return vec2(cos(a), sin(a));
}

// Smooth gradient noise, about 0..1 (no blocky grid, as value noise has)
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = dot(grad(i), f);
	float b = dot(grad(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
	float c = dot(grad(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
	float d = dot(grad(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));
	return 0.5 + 0.7 * mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.55;
	mat2 turn = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int k = 0; k < 4; k++) {
		v += a * noise(p);
		p = turn * p * 2.02 + vec2(1.7, 9.2);
		a *= 0.48;
	}
	return v;
}

// A rounded box's signed distance: half size b, corner radius r (below 0 inside).
float rbox(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 px = UV * size;
	vec2 mid = size * 0.5;
	float outer = rbox(px - mid, mid, min(8.0, mid.y));
	float inner = rbox(px - mid, mid - vec2(border), min(6.0, mid.y - border));
	vec2 lu = (px - vec2(border)) / (size - 2.0 * border);  // 0..1 over the glass, y down
	if (mirror) {
		lu.x = 1.0 - lu.x;
	}

	// the liquid: churning red clouds, in units of the bar's height
	vec2 q = px / size.y * 1.1;
	float t = TIME * 0.12;
	vec2 warp = vec2(fbm(q * 1.2 + vec2(t, -0.7 * t)), fbm(q * 1.2 + vec2(5.2 - 0.8 * t, 1.3 + t)));
	float cloud = fbm(q + warp * 1.9 + vec2(-0.6 * t, 0.3 * t));
	vec3 liquid = mix(deep_col, body_col, smoothstep(0.3, 0.72, cloud));
	liquid = mix(liquid, hot_col, smoothstep(0.66, 0.9, cloud) * 0.5);
	liquid *= mix(1.25, 0.55, lu.y);
	liquid *= 1.0 + flash * 0.8;

	// the empty glass: dark, a little smoky; the part just lost, pale over it
	float smoke = fbm(q * 1.4 + vec2(0.3 * t, 0.0));
	vec3 empty = vec3(0.05, 0.05, 0.06) + vec3(0.06) * smoke;
	vec3 lost = mix(empty, lost_col, 0.5);
	vec3 col = lu.x < fill ? liquid : (lu.x < trail ? lost : empty);
	float body = lu.x < fill ? 1.0 : (lu.x < trail ? lost_alpha : empty_alpha);

	// the meniscus: a glowing red line where the liquid ends (none when full or empty)
	float edge = abs(lu.x - fill) * (size.x - 2.0 * border);
	col += edge_col * exp(-edge / 2.5) * 1.3 * step(0.001, fill) * step(fill, 0.999);

	// the glass: shaded in at its edges, a soft shine along its top
	col *= 1.0 - 0.5 * smoothstep(-7.0, 0.0, inner);
	col += vec3(1.0) * smoothstep(0.45, 0.12, lu.y) * smoothstep(0.02, 0.12, lu.y) * 0.08;
	col += vec3(1.0, 0.95, 0.9) * exp(-pow((lu.y - 0.22) * 8.0, 2.0)) * 0.1;

	// the iron frame: lit from above, a little worn, a bright rim on its outer edge; see-through (frame_alpha)
	vec3 iron = vec3(0.07, 0.068, 0.065) + vec3(0.07) * (1.0 - UV.y);
	iron *= 0.85 + 0.3 * noise(px * 0.35);
	iron += vec3(0.06) * smoothstep(-0.8, 0.0, outer) * (1.0 - UV.y);
	float frame = clamp(inner + 0.5, 0.0, 1.0);
	col = mix(col, iron, frame);

	COLOR = vec4(col, clamp(0.5 - outer, 0.0, 1.0) * mix(body, frame_alpha, frame));
}
