shader_type canvas_item;

uniform bool homeward = false;
uniform bool cool_ribbon = false;
varying vec4 tint;
void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 uv = UV;
	float loose = smoothstep(0.13, 0.94, uv.x);
	float gust = TIME * 3.0 - uv.x * 9.0;
	uv.y += loose * (0.026 * sin(gust) + 0.013 * sin(gust * 1.71));
	vec4 paint = texture(TEXTURE, uv);
	if (cool_ribbon) {
		float dye = smoothstep(0.06, 0.28, paint.r - max(paint.g, paint.b));
		paint.rgb = mix(paint.rgb, paint.r * vec3(0.23, 0.54, 0.88), dye);
	} else if (homeward) {
		// Keep the pole and the stitched highlights, dye only the scarlet cloth.
		float dye = smoothstep(0.06, 0.28, paint.r - max(paint.g, paint.b));
		paint.gb = mix(paint.gb, paint.rr, vec2(0.62, 0.13) * dye);
		// A single bound stripe stays legible against the brass bells in grey.
		float band = abs(uv.x - 0.34 + 0.18 * (uv.y - 0.24));
		float silk = 1.0 - smoothstep(0.075, 0.09, band);
		float thread = 1.0 - smoothstep(0.028, 0.04, band);
		vec3 weave = mix(vec3(0.08, 0.16, 0.21), vec3(1.0, 0.98, 0.84), thread);
		paint.rgb = mix(paint.rgb, weave * (0.56 + 0.5 * paint.r), silk);
	}
	COLOR = paint * tint;
}
