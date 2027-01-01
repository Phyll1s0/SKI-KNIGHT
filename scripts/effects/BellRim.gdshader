shader_type canvas_item;

// The painted clapper is part of the bell sheet. Leave an open rim;
// the actual carried tongue and its swing are separate from the casting.
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 p = UV / TEXTURE_PIXEL_SIZE - vec2(953.0, 874.0);
	float x = abs(p.x);
	if (x < 43.0 && p.y > -3.0) {
		float side = 1.0 - smoothstep(29.0, 42.0, x);
		float edge = max(1.0, fwidth(p.y));
		float mouth = smoothstep(-3.0, 0.0, p.y) * side;
		vec3 inside = mix(vec3(0.118, 0.09, 0.076), vec3(0.265, 0.208, 0.138),
				smoothstep(8.0, 31.0, p.y));
		COLOR.rgb = mix(COLOR.rgb, inside * tint.rgb, mouth);
		COLOR.a *= 1.0 - side * smoothstep(30.0 - edge, 30.0 + edge, p.y);
	}
}
