shader_type canvas_item;

// Only light the painted tunnel recess. The skier and the snow stay in
// front of it, even on a bridge with a second, lower road in the frame.
uniform vec2 base_uv;
uniform vec2 span_uv;
uniform bool lit;
uniform bool main_pass;
uniform bool back;
uniform float opening = -1.0;
uniform sampler2D destination : source_color, filter_linear, repeat_disable;
uniform vec2 sight = vec2(0.0);
uniform vec2 view_span = vec2(1.0);
uniform bool returning = false;
// Red cloth identifies only the next turn. On the way back the same
// painted fibres carry a blue cast, without changing the snowy lintel.
uniform bool cool_ribbon = false;

void fragment() {
	vec2 p = (UV - base_uv) / span_uv;
	if (cool_ribbon) {
		float cloth = smoothstep(0.027, 0.19, COLOR.r - max(COLOR.g, COLOR.b));
		vec3 thread = COLOR.r * vec3(0.22, 0.56, 0.94) + COLOR.g * vec3(0.35, 0.18, 0.03);
		COLOR.rgb = mix(COLOR.rgb, thread, cloth);
	}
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
	// Workshop doors look into the opposite room. The outer sill and the
	// dark sides of the tunnel stay opaque; a barred door shows no vista.
	if (lit && sight.y > 0.0) {
		vec2 pane = (p - vec2(0.5, 0.805)) / vec2(0.165, 0.225);
		float aperture = (1.0 - smoothstep(0.68, 1.09, length(pane))) * shade;
		vec3 glimpse = texture(destination, sight + pane * view_span * vec2(0.145, 0.29)).rgb;
		COLOR.rgb = mix(COLOR.rgb, glimpse, aperture * (returning ? 0.42 : 0.93));
	}
	if (opening >= 0.0) {
		float crown = 1.0 - smoothstep(0.34, 0.55, p.y);
		float glint = 1.0 - smoothstep(0.015, 0.19, abs(p.x + p.y * 0.42 - opening * 1.85 + 0.22));
		COLOR.rgb *= mix(vec3(0.53, 0.65, 0.79), vec3(1.0), 1.0 - crown * (1.0 - opening));
		COLOR.rgb += crown * glint * (0.06 + COLOR.rgb * 0.63);
	}
}
