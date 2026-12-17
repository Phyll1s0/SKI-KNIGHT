shader_type canvas_item;

uniform float pressure = 0.0;
uniform float phase = 0.0;
uniform bool primed = false;

void fragment() {
	vec2 sheet = vec2(textureSize(TEXTURE, 0));
	vec2 px = UV * sheet;
	// Distort just the vertical water curtain. The lintel and the foam on
	// the sill must not move with it, even when the wheel is at full speed.
	float flow = smoothstep(113.0, 124.0, px.x) * (1.0 - smoothstep(273.0, 283.0, px.x))
		* smoothstep(365.0, 393.0, px.y) * (1.0 - smoothstep(466.0, 497.0, px.y));
	float eddy = sin(px.x * 0.16 + phase * 2.0) + 0.56 * sin(phase * 3.0 - px.x * 0.42);
	vec2 delta = vec2(1.9 * eddy, 7.0 * sin(px.y * 0.107 - phase * 3.0 + eddy));
	vec3 moving = texture(TEXTURE, UV + delta * flow * pressure / sheet).rgb;
	float ripple = sin(0.224 * px.y - phase * 6.0 + eddy);
	vec3 ice = vec3(0.52, 0.65, 0.74) * COLOR.rgb + vec3(0.09, 0.10, 0.12);
	vec3 melt = moving * (1.10 + 0.14 * ripple);
	float trickle = primed ? (1.0 - pressure) * (1.0 - smoothstep(6.0, 19.0, abs(px.x - 201.0))) : 0.0;
	float splash = 0.5 + 0.5 * sin(px.y * 0.19 - TIME * 10.0 + eddy);
	vec3 current = mix(ice, melt, pressure) + vec3(0.32, 0.54, 0.64) * trickle * (0.68 + 0.32 * splash);
	COLOR.rgb = mix(COLOR.rgb, current, flow);
}
