shader_type canvas_item;

// The same painted fall that drives the mill, spilling around the rising ice.
varying float pressure;

void vertex() {
	pressure = COLOR.a;
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float h = UV.y;
	float time = TIME * 5.0;
	float eddy = sin(x * 17.0 + time) + 0.55 * sin(x * 43.0 - time * 1.3);
	float wash = sin(13.0 * h - time + eddy);
	float spread = smoothstep(0.48, 1.0, h);
	float edge = abs(x + 0.018 * wash) + 0.06 * eddy;
	float flow = 1.0 - smoothstep(0.55 + 0.14 * spread, 0.86 + 0.1 * spread, edge);
	flow *= smoothstep(0.0, 0.13, h) * (1.0 - smoothstep(0.79, 1.0, h + 0.033 * eddy));
	vec2 p = vec2(199.0 + x * 66.0 + 2.0 * sin(8.0 * h + time), 371.0 + 112.0 * h + 6.0 * wash);
	vec3 water = texture(TEXTURE, p * TEXTURE_PIXEL_SIZE).rgb;
	vec3 foam = vec3(0.22, 0.28, 0.31) * smoothstep(0.63, 0.88, h + 0.06 * wash);
	COLOR = vec4(water * (1.14 + 0.16 * wash) + foam, flow * pressure * 0.86);
}
