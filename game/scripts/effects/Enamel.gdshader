shader_type canvas_item;

// Tint the metal and cloth midtones, leaving warm fittings, ink and frost intact.
uniform vec4 enamel : source_color;
uniform vec4 rim : source_color;
uniform float weight = 0.54;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 paint = texture(TEXTURE, UV);
	float luma = dot(paint.rgb, vec3(0.26, 0.62, 0.12));
	float cool = smoothstep(-0.13, 0.11, paint.b - paint.r);
	float mid = smoothstep(0.06, 0.31, luma) * (1.0 - smoothstep(0.72, 0.98, luma));
	vec3 dyed = mix(enamel.rgb, rim.rgb, smoothstep(0.28, 0.92, luma));
	vec3 color = mix(paint.rgb, dyed, weight * mid * mix(0.24, 1.0, cool));
	float edge = max(0.0,paint.a - texture(TEXTURE, UV - TEXTURE_PIXEL_SIZE*vec2(1.5,2.5)).a);
	color = mix(color, rim.rgb, edge*0.44);
	COLOR = vec4(color,paint.a) * tint;
}
