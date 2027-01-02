shader_type canvas_item;
render_mode unshaded;
uniform vec4 rim : source_color = vec4(0.32,0.9,1.0,1.0);
varying vec4 tint;
void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 ink = texture(TEXTURE, UV);
	float value = dot(ink.rgb, vec3(0.23,0.65,0.12));
	vec3 tone = mix(vec3(0.032,0.18,0.36), rim.rgb, 0.36 + value * 0.76);
	float shimmer = sin(36.0 * UV.y + TIME * 4.1) * 0.08;
	COLOR = vec4(tone + vec3(shimmer + value * value * 0.32), ink.a) * tint;
}
