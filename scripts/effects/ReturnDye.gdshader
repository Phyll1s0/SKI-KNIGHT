shader_type canvas_item;
render_mode unshaded;

// The blue return length is woven from the same brocade. Leave the
// gold thread, its shadows and the glints on the ski edge intact.
void fragment() {
	vec3 silk = COLOR.rgb;
	float red = smoothstep(0.035, 0.185, silk.r - 1.76 * silk.g);
	vec3 indigo = vec3(silk.b * 0.54, silk.r * 0.77, silk.r * 1.29);
	COLOR.rgb = mix(silk, indigo, red);
}
