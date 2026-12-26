shader_type canvas_item;

uniform float strength : hint_range(0.0, 2.0) = 1.0;

// Soft rising streamers and short, faster trails of entrained snow.
void fragment() {
	float y = UV.y;
	float x = UV.x - 0.5;
	float edge = smoothstep(0.0, 0.17, y) * smoothstep(0.0, 0.15, 1.0 - y);
	float drift = 0.08 * sin(y * 8.0 + TIME * 2.4);
	float gust = 0.0;
	for (int i = 0; i < 2; i++) {
		float phase = float(i) * 3.14159;
		float d = x - drift - (0.13 + 0.14 * y) * sin(7.0 * y + phase + TIME * 1.8);
		float pulse = sin(9.0 * y + TIME * 5.0 + phase);
		gust += (0.039 + 0.033 * pulse) * exp(-90.0 * d * d);
		gust += (0.136 + 0.118 * pulse) * exp(-3800.0 * d * d);
	}
	vec2 p = vec2((x - drift) * 8.0, y * 5.0);
	p.y += TIME * (3.0 + 0.87 * sin(floor(p.x) * 13.0));
	p.y += 12.7 * sin(floor(p.x) * 4.7);
	vec2 speck = (fract(p) - 0.5) * vec2(8.0, 4.3);
	float snow = 0.52 * exp(-dot(speck, speck) * 2.3);
	float fade = edge * (1.0 - smoothstep(0.28, 0.49, abs(x)));
	COLOR = vec4(0.84, 0.97, 1.0, min(1.0, (gust + snow) * fade * strength) * COLOR.a);
}
