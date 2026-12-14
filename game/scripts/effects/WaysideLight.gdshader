shader_type canvas_item;

// Only light the painted tunnel recess. The skier and the snow stay in
// front of it, even on a bridge with a second, lower road in the frame.
uniform vec2 base_uv;
uniform vec2 span_uv;
uniform bool lit;
uniform bool main_pass;
uniform bool back;
uniform float opening = -1.0;

void fragment() {
	vec2 p = (UV - base_uv) / span_uv;
	vec2 d = (p - vec2(0.5, 0.845)) * vec2(5.7, 3.45);
	float inside = 1.0 - smoothstep(0.3, 1.15, length(d));
	float shade = 1.0 - smoothstep(0.04, 0.26, COLOR.g);
	vec3 cold = vec3(0.08, 0.145, 0.22);
	vec3 warm = vec3(0.34, 0.215, 0.085);
	float strength = lit ? 1.0 : 0.24;
	if (main_pass) {
		strength = lit ? 0.67 : 0.0;
	}
	float waver = 0.96 + 0.04 * sin(TIME * 3.6 + d.x * 1.4);
	COLOR.rgb += mix(cold, warm, float(lit && (!main_pass || !back))) * inside * shade * strength * waver;
	if (opening >= 0.0) {
		float crown = 1.0 - smoothstep(0.34, 0.55, p.y);
		float glint = 1.0 - smoothstep(0.015, 0.19, abs(p.x + p.y * 0.42 - opening * 1.85 + 0.22));
		COLOR.rgb *= mix(vec3(0.53, 0.65, 0.79), vec3(1.0), 1.0 - crown * (1.0 - opening));
		COLOR.rgb += crown * glint * (0.06 + COLOR.rgb * 0.63);
	}
}
