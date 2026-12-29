shader_type canvas_item;

uniform float swing = 0.0;
varying vec4 modulate_color;

void vertex() {
	modulate_color = COLOR;
}

// Only the bronze bell and its long ribbon move. Keep the supports on the snow.
void fragment() {
	vec2 p = UV / TEXTURE_PIXEL_SIZE;
	float below = max(p.y - 668.0, 0.0);
	float pivot = smoothstep(0.0, 28.0, below);
	float half_width = mix(71.0, 34.0, smoothstep(789.0, 838.0, p.y));
	float strand = 1.0 - smoothstep(half_width, half_width + 21.0, abs(p.x - 1294.0));
	vec2 move = vec2(swing * below, -0.5 * swing * swing * below);
	COLOR = texture(TEXTURE, UV - move * TEXTURE_PIXEL_SIZE * strand * pivot) * modulate_color;
}
