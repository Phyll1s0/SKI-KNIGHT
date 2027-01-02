shader_type canvas_item;
render_mode unshaded;

// Follow the dark cut in the existing copper. Crossing the engraved
// bands should leave flecks of gold, not draw a second crack over them.
uniform float heat : hint_range(0.0, 1.0);
uniform float wave : hint_range(0.0, 1.0);

void fragment() {
	vec2 p = UV / TEXTURE_PIXEL_SIZE;
	float h = 343.0 - p.y;
	float dx = p.x - (894.0 + 0.59 * h);
	float reach = (1.0 - smoothstep(5.0, 16.0, abs(dx))) * smoothstep(-2.0, 5.0, h)
			* (1.0 - smoothstep(188.0, 210.0, h));
	vec3 raw = texture(TEXTURE, UV).rgb;
	float cut = 1.0 - smoothstep(0.135, 0.323, dot(raw, vec3(0.62, 0.26, 0.12)));
	float pulse = 1.0 - smoothstep(8.0, 67.0, abs(h - 340.0 * (1.0 - wave)));
	float coal = heat * (0.85 + 0.18 * sin(0.17 * h - TIME * 4.0)) + pulse * wave;
	vec3 ember = vec3(1.22, 0.37, 0.03) + smoothstep(0.61, 1.45, coal) * vec3(0.1, 0.6, 0.27);
	COLOR.rgb += ember * reach * coal * (cut + 0.11);
}
