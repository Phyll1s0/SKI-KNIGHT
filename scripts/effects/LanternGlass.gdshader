shader_type canvas_item;

uniform bool burning;
uniform bool mine;

void fragment() {
	// Choose the hot pane by its value and warmth. Leave the brass outline
	// and the chain alone, even when the shaft light is blue.
	vec3 paint = COLOR.rgb;
	float pane = smoothstep(0.42, 0.87, paint.r) * smoothstep(0.07, 0.36, paint.r - paint.b);
	vec3 cooled = vec3(0.2, 0.31, 0.39) * (0.55 + paint.g * 0.48);
	vec3 ice = mix(vec3(0.05, 0.57, 0.87), vec3(0.86, 1.0, 1.0), smoothstep(0.38, 1.0, paint.g));
	vec3 flame = mine ? ice : paint;
	COLOR.rgb = mix(paint, burning ? flame : cooled, pane);
}
