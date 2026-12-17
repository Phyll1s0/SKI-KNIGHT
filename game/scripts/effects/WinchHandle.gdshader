shader_type canvas_item;

// Register the painted handle to the small axle, not the centre of the drum.
uniform float pull : hint_range(0.0, 1.0);
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

float handle(vec2 p) {
	float along = clamp(dot(p, vec2(36.0, -88.0)) / 9040.0, 0.0, 1.0);
	float width = mix(7.5, 14.5, smoothstep(0.41, 0.51, along));
	return (1.0 - smoothstep(width - 1.5, width, length(p - vec2(36.0, -88.0) * along)))
		* smoothstep(14.0, 21.0, -p.y);
}

void fragment() {
	vec2 axle = vec2(1149.0 + 322.0, 32.0 + 173.0);
	vec2 p = UV / TEXTURE_PIXEL_SIZE - axle;
	float angle = 1.09 * pull;
	float c = cos(angle);
	float s = sin(angle);
	vec2 source = mat2(vec2(c,s), vec2(-s,c)) * p;
	vec4 arm = texture(TEXTURE, (source + axle) * TEXTURE_PIXEL_SIZE) * tint;
	arm.a *= handle(source);
	vec4 base = COLOR;
	base.a *= 1.0 - handle(p);
	float a = arm.a + base.a * (1.0 - arm.a);
	vec3 paint = (arm.rgb * arm.a + base.rgb * base.a * (1.0 - arm.a)) / max(a, 0.001);
	COLOR = mix(COLOR, vec4(paint, a), smoothstep(0.0, 0.06, pull));
}
