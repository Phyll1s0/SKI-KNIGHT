shader_type canvas_item;

varying vec4 paint;

void vertex() {
	paint = COLOR;
}

void fragment() {
	// The crest sprites and their fine edge use ordinary canvas UVs.
	if (UV.x >= 2.0) {
		// Overlap the ends of the painting instead of mirroring every vein.
		float u = fract(UV.x);
		if (UV.y > 0.8) {
			float ripple = 0.004 * sin(UV.y * 141.0 + TIME * 1.6 + u * 31.4159);
			u = fract(u + ripple * smoothstep(0.83, 0.88, UV.y));
		}
		float x = u * 0.84 + 0.006;
		vec4 bed = texture(TEXTURE, vec2(x, UV.y));
		if (u < 0.17) {
			vec4 left = texture(TEXTURE, vec2(x + 0.84, UV.y));
			bed = mix(left, bed, smoothstep(0.0, 0.17, u));
		}
		COLOR = bed * paint;
	}
}
