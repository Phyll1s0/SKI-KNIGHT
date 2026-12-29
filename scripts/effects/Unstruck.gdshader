shader_type canvas_item;

// The same engraving in unpolished silver, without the enamel.
void fragment() {
	float light = dot(COLOR.rgb, vec3(0.24, 0.66, 0.10));
	COLOR.rgb = mix(vec3(0.035, 0.083, 0.10), vec3(0.62, 0.75, 0.75), light);
}
