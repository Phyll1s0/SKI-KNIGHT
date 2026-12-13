shader_type canvas_item;
render_mode unshaded;

// Two consecutive banks in one atlas. Only the unlit ice between them
// overlaps; the workshop and wheel are unique landmarks, never mirrored.
void fragment() {
	vec2 p = UV;
	float river = smoothstep(0.865, 0.95, p.y);
	float drift = sin(p.y * 210.0 + TIME * 1.6 + sin(51.0 * p.x));
	p.x += river * drift * 0.00024;
	float v = mix(0.005, 0.493, p.y);
	vec3 west = texture(TEXTURE, vec2(clamp(p.x / 0.53, 0.001, 0.999), v)).rgb;
	vec3 east = texture(TEXTURE, vec2(clamp((p.x - 0.47) / 0.53, 0.001, 0.999), v + 0.5)).rgb;
	vec3 scene = mix(west, east, smoothstep(0.47, 0.53, p.x));
	float ends = smoothstep(0.0, 0.044, min(p.x, 1.0 - p.x));
	float mouth = smoothstep(0.04, 0.23, p.y);
	COLOR = vec4(scene * (0.79 + 0.015 * river * drift), ends * mouth);
}
