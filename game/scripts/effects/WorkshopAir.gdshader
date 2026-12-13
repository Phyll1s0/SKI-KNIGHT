shader_type canvas_item;

// Recede the painted machinery and sail behind their matching combatants.
uniform float saturation : hint_range(0.0, 1.0) = 0.68;
uniform vec3 haze : source_color = vec3(0.20, 0.29, 0.39);

void fragment() {
	float band_y = fract(UV.y * 3.0);
	float depth = smoothstep(0.08, 0.58, band_y);
	float value = dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722));
	vec3 paint = mix(vec3(value), COLOR.rgb, mix(0.94, saturation, depth));
	COLOR.rgb = mix(paint, haze, 0.04 + 0.21 * depth);
}
