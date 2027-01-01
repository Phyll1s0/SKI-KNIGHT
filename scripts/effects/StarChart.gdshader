shader_type canvas_item;

// The engraving stays still in the sky. The optics sweep through its
// gold leaf, first outlining the figure, then developing the blue enamel.
uniform float light : hint_range(0.0, 1.0) = 0.0;
uniform float phase = 0.0;
varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec4 pigment = COLOR;
	float shine = clamp(pigment.r - 0.35 * pigment.b, 0.0, 1.0);
	float x = at.x - at.y * 0.33;
	float beam = 1.0 - smoothstep(0.0, 34.0, abs(x + 360.0 - 730.0 * fract(phase * 0.31)));
	float leaf = smoothstep(0.18, 0.56, shine);
	vec3 blue = vec3(0.055, 0.15, 0.37) + vec3(0.09, 0.63, 0.6) * pigment.g;
	vec3 gilt = mix(blue, pigment.rgb * vec3(1.28, 1.14, 0.89), leaf);
	vec3 lit = mix(gilt, pigment.rgb, light * 0.53);
	lit += (leaf * 0.34 + 0.1) * beam * vec3(1.0, 0.92, 0.55);
	float density = mix(0.39 + 0.38 * leaf, 0.94, light);
	COLOR = vec4(lit, pigment.a * density);
}
