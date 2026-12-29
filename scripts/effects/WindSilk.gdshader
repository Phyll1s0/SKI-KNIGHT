shader_type canvas_item;

uniform vec4 silk_rect;

void fragment() {
	// The staff stays planted while a fold runs from the knot to the tip.
	vec2 st = (UV / TEXTURE_PIXEL_SIZE - silk_rect.xy) / silk_rect.zw;
	float loose = smoothstep(0.41, 0.96, st.x);
	float ripple = 0.034 * sin(13.0 * st.x - TIME * 8.1) + 0.014 * sin(27.0 * st.x - TIME * 12.3);
	st.y += loose * (ripple + 0.13 + 0.03 * sin(TIME * 3.7));
	vec2 sample_uv = (silk_rect.xy + st * silk_rect.zw) * TEXTURE_PIXEL_SIZE;
	vec4 cloth = texture(TEXTURE, sample_uv);
	cloth.rgb *= mix(vec3(1.0), vec3(1.55, 1.10, 0.95) + 3.3 * ripple, smoothstep(0.35, 0.48, st.x));
	cloth.a *= 1.0 - step(1.0, st.y);
	COLOR = cloth;
}
