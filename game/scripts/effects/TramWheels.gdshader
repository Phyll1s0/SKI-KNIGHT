shader_type canvas_item;

uniform float roll = 0.0;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 at = UV / TEXTURE_PIXEL_SIZE;
	vec2 hub = vec2(at.x < 320.0 ? 203.0 : 439.0, 1122.0);
	vec2 spoke = at - hub;
	float turn = -roll * (1.0 - smoothstep(51.0, 59.0, length(spoke)));
	float s = sin(turn);
	float c = cos(turn);
	COLOR = texture(TEXTURE, (hub + mat2(vec2(c, s), vec2(-s, c)) * spoke) * TEXTURE_PIXEL_SIZE) * tint;
}
