shader_type canvas_item;

// A reflection in the old glasses. The coarse ridge of ice along the
// back thins to loose sparkles at the edge of a memory.
uniform float amount : hint_range(0, 1) = 1.0;
uniform float time;
uniform bool reflection;

void fragment() {
	vec4 coat = texture(TEXTURE, UV);
	float base = smoothstep(0.055, 0.69, coat.a);
	vec3 tint = coat.rgb;
	if (reflection) {
		float light = dot(coat.rgb, vec3(0.27, 0.54, 0.19));
		float sweep = 0.5 + 0.5 * sin((UV.x + 0.39 * UV.y) * 64.0 - time * 3.5);
		vec3 frost = mix(vec3(0.18, 0.42, 0.65), vec3(0.86, 1.0, 0.98), light);
		tint = mix(coat.rgb, frost, 0.56) + vec3(0.09, 0.21, 0.25) * pow(sweep, 4.0);
		tint += (1.0 - base) * vec3(0.32, 0.63, 0.62);
		base *= 0.78 + 0.12 * sweep;
	}
	COLOR = vec4(tint, base * amount);
}
