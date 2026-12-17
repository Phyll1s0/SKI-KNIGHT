shader_type canvas_item;

uniform float pressure : hint_range(0.0, 1.0);
uniform bool twin;
uniform sampler2D cascade : source_color, filter_linear_mipmap;

// Both outlets use the same painted cascade as the mill upstream. The
// pressure reaches the two stone lips a beat after the glass begins to fill.
vec3 runoff(vec2 p, vec3 stone) {
	float side = p.x < 935.0 ? -1.0 : 1.0;
	float h = (p.y - 489.0) / 99.0;
	float t = TIME * 6.0 + 3.0 * side;
	float spread = smoothstep(0.55, 1.0, h);
	float x = (p.x - (936.0 + 242.0 * side)) / (32.0 + 29.0 * spread);
	float wave = sin(22.0 * x + t) * 0.36 + sin(39.0 * x - t * 1.3) * 0.28;
	float edge = 1.0 - smoothstep(0.63, 1.0, abs(x) + wave * 0.18);
	float front = smoothstep(0.18, 0.86, pressure);
	float flow = edge * smoothstep(0.0, 0.12, h) * (1.0 - smoothstep(0.87, 1.0, h));
	flow *= 1.0 - smoothstep(front - 0.10, front + 0.02, h);
	vec2 px = vec2(200.0 + x * 63.0 + side * 9.0 + 2.0 * sin(t + h * 9.0),
				   368.0 + h * 121.0 + 6.0 * sin(t - h * 7.0 + wave * 2.0));
	vec3 water = texture(cascade, px / vec2(textureSize(cascade, 0))).rgb;
	return mix(stone, water * (1.18 + 0.19 * sin(t * 2.0 - h * 18.0 + wave)), flow);
}

void fragment() {
	vec2 p = UV * vec2(textureSize(TEXTURE, 0));
	float center = twin ? (p.x < 934.0 ? 830.0 : 1040.0) : 435.0;
	float bottom = twin ? 354.0 : 332.0;
	float top = twin ? 269.0 : 226.0;
	float glass = (1.0 - smoothstep(11.0, 15.0, abs(p.x - center))) *
			smoothstep(top, top + 5.0, p.y) * (1.0 - smoothstep(bottom - 5.0, bottom, p.y));
	float meniscus = mix(bottom, top, pressure);
	float fill = smoothstep(meniscus - 1.0, meniscus + 4.0, p.y);
	vec3 tint = mix(COLOR.rgb * vec3(0.34, 0.36, 0.47), COLOR.rgb * 1.32, fill);
	tint += vec3(0.45, 0.57, 0.59) * (1.0 - smoothstep(0.0, 5.0, abs(p.y - meniscus)));
	COLOR.rgb = mix(COLOR.rgb, tint, glass);
	if (twin && pressure > 0.18 && p.y > 488.0) {
		COLOR.rgb = runoff(p, COLOR.rgb);
	}
}
