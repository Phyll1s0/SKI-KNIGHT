shader_type canvas_item;

varying vec4 tint;
void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 uv = UV;
	float loose = smoothstep(0.13, 0.94, uv.x);
	float gust = TIME * 3.0 - uv.x * 9.0;
	uv.y += loose * (0.026 * sin(gust) + 0.013 * sin(gust * 1.71));
	COLOR = texture(TEXTURE, uv) * tint;
}
