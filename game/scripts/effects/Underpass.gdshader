shader_type canvas_item;

varying vec4 rock_light;

void vertex() {
	rock_light = COLOR;
}

void fragment() {
	vec4 cutout = texture(TEXTURE, UV);
	// The painted plate includes pale atmospheric wash inside the arch.
	// Only its opaque stone and timber belong in front of the moving vista.
	float coverage = smoothstep(0.79, 0.98, cutout.a);
	COLOR = vec4(cutout.rgb, coverage) * rock_light;
}
