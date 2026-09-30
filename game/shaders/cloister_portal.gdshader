shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
varying vec2 local_position;

void vertex() {
	local_position = VERTEX.xy;
}

void fragment() {
	vec2 p = local_position;
	float wave = sin(p.y * 5.0 - TIME * 1.3 + sin(p.x * 4.0)) * 0.5 + 0.5;
	float edge = pow(abs(p.x) / 1.03, 3.0);
	vec3 color = mix(vec3(0.035, 0.16, 0.18), vec3(0.18, 0.72, 0.60), wave * 0.19 + edge * 0.55);
	float motes = pow(max(0.0, sin(p.x * 42.0 + p.y * 13.0 + TIME) * sin(p.y * 21.0 - TIME)), 22.0);
	ALBEDO = color + motes * 0.5;
}
