shader_type canvas_item;

// Only light the painted tunnel recess. The skier and the snow stay in
// front of it, even on a bridge with a second, lower road in the frame.
uniform vec2 base_uv;
uniform vec2 span_uv;
uniform bool lit;
uniform bool main_pass;
uniform bool back;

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
}
