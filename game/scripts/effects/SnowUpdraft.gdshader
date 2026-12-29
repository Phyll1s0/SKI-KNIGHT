shader_type canvas_item;

uniform float strength : hint_range(0.0, 2.0) = 1.0;

// Soft rising streamers and short, faster trails of entrained snow.
void fragment() {
	float y = UV.y;
	float x = UV.x - 0.5;
	float edge = smoothstep(0.0, 0.17, y) * smoothstep(0.0, 0.15, 1.0 - y);
	float drift = 0.08 * sin(y * 8.0 + TIME * 2.4);
	float gust = 0.0;
	float lee = 0.0;
	for (int i = 0; i < 2; i++) {
		float phase = float(i) * 3.14159;
		float d = x - drift - (0.13 + 0.14 * y) * sin(7.0 * y + phase + TIME * 1.8);
		float pulse = sin(9.0 * y + TIME * 5.0 + phase);
		// A pale edge and a little blue on its lee side keep the
		// streamer readable against both the sky and dark stone.
		gust += (0.057 + 0.037 * pulse) * exp(-90.0 * d * d);
		gust += (0.28 + 0.18 * pulse) * exp(-3100.0 * d * d);
		float trough = d + 0.031;
		lee += (0.135 + 0.085 * pulse) * exp(-1020.0 * trough * trough);
	}
	vec2 p = vec2((x - drift) * 8.0, y * 5.0);
	p.y += TIME * (3.0 + 0.87 * sin(floor(p.x) * 13.0));
	p.y += 12.7 * sin(floor(p.x) * 4.7);
	vec2 speck = (fract(p) - 0.5) * vec2(7.0, 3.8);
	float snow = 0.82 * exp(-dot(speck, speck) * 2.3);
	float fade = edge * (1.0 - smoothstep(0.28, 0.49, abs(x)));
	float mist = lee + gust + snow;
	vec3 ice = mix(vec3(0.08, 0.38, 0.50), vec3(0.88, 0.99, 1.0), (gust + snow) / max(mist, 0.0001));
	COLOR = vec4(ice, min(1.0, mist * fade * strength) * COLOR.a);
}
