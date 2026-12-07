shader_type canvas_item;

// AlpineExposure maps each exposed top to v=0.008, independently of slope.
uniform vec4 rock_tint : source_color = vec4(1.0);
varying vec4 tint;
void vertex() {
	tint = COLOR;
}
void fragment() {
	// Stagger the mirrored faces so the strata don't form a chevron at tile edges.
	float join = abs(fract(UV.x + 0.5) - 0.5);
	vec2 inset = UV + vec2(0.46 + 0.022 * sin(UV.y * 16.0), 0.0);
	vec4 stone = mix(texture(TEXTURE, inset), texture(TEXTURE, UV),
		smoothstep(0.03, 0.24, join)) * rock_tint;
	float d = max(0.0, UV.y - 0.008);
	float shade = smoothstep(0.002, 0.009, d) * (1.0 - smoothstep(0.009, 0.024, d));
	// A wind-cut snowpack over the rock, not a second ledge.
	float x = UV.x * 895.0;
	float melt = 0.064 + 0.008 * sin(x * 0.053) + 0.004 * cos(x * 0.13);
	float ice = 1.0 - smoothstep(0.012, melt, d);
	vec3 powder = mix(stone.rgb, vec3(0.81, 0.91, 0.99), ice * 0.66);
	vec3 packed = mix(powder, vec3(0.30, 0.49, 0.65), 0.46 * shade);
	vec3 crest = mix(packed, vec3(0.96, 0.99, 1.0), 1.0 - smoothstep(0.003, 0.009, d));
	COLOR = tint * vec4(crest, stone.a);
}
