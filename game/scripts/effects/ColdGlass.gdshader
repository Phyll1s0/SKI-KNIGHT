shader_type canvas_item;

// Suppress luminous glass while keeping the metal frame readable.
void fragment() {
	float luma = dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722));
	COLOR.rgb = mix(COLOR.rgb * 0.65, vec3(0.32, 0.44, 0.55) * luma, smoothstep(0.32, 0.83, luma));
}
