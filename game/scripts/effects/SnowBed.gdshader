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
		// Two sunken ruts, not two painted stripes. Keep the dry, broken
		// shoulder of the painting, but put the warm light inside the cuts.
		if (UV.y > 0.4 && UV.y < 0.6) {
			float v = (UV.y * 1024.0 - 414.0) / 196.0;
			float drift = 0.015 * sin(UV.x * 15.3) + 0.006 * sin(UV.x * 56.8);
			float rut = min(abs(v - 0.34 + drift), abs(v - 0.68 + drift));
			float snow = smoothstep(0.83, 0.99, bed.r);
			float pressure = (1.0 - smoothstep(0.04, 0.101, rut)) * (1.0 - snow * 0.58);
			bed.rgb *= mix(vec3(0.92, 0.98, 1.05), vec3(0.77, 0.69, 0.55), pressure);
		}
		COLOR = bed * paint;
	}
}
