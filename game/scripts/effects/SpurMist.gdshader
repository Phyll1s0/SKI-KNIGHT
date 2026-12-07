shader_type canvas_item;

// Preserve the contact under the shelf, then recede into the valley.
void fragment() {
	float depth = smoothstep(0.54, 0.96, UV.y);
	COLOR.rgb = mix(COLOR.rgb, vec3(0.32, 0.45, 0.59), 0.45 * depth);
	COLOR.a *= 1.0 - depth * 0.67;
}
