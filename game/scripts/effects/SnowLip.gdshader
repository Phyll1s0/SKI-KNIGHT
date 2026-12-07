shader_type canvas_item;

// AlpineExposure maps each exposed top to v=0.008, independently of slope.
uniform vec4 rock_tint : source_color = vec4(1.0);
uniform sampler2D firn : source_color, filter_linear;
uniform float blend;
varying vec2 rock_edge;
void vertex() {
	rock_edge = vec2(COLOR.r, VERTEX.y);
}
void fragment() {
	// Stagger the mirrored faces so the strata don't form a chevron at tile edges.
	float join = abs(fract(UV.x + 0.5) - 0.5);
	vec2 inset = UV + vec2(0.46 + 0.022 * sin(UV.y * 16.0), 0.0);
	vec4 stone = mix(texture(TEXTURE, inset), texture(TEXTURE, UV),
		smoothstep(0.03, 0.24, join)) * rock_tint;
	float d = max(0.0, UV.y - 0.008);
	float u = abs(mod(UV.x * 1.86, 2.0) - 1.0);
	vec2 sample_at = vec2(u, min(0.99, d * (1.0 + 1.45 * exp(-d * 3.8))));
	vec4 section = texture(firn, sample_at);
	float layer = mix(blend, min(blend, 0.44), smoothstep(0.38, 0.95, d));
	stone = mix(stone, section * rock_tint, layer);
	float shade = smoothstep(0.002, 0.009, d) * (1.0 - smoothstep(0.009, 0.024, d));
	// A wind-cut snowpack over the rock, not a second ledge.
	float x = UV.x * 895.0;
	float melt = 0.064 + 0.008 * sin(x * 0.053) + 0.004 * cos(x * 0.13);
	float ice = 1.0 - smoothstep(0.012, melt, d);
	vec3 powder = mix(stone.rgb, vec3(0.81, 0.91, 0.99), ice * 0.66);
	vec3 packed = mix(powder, vec3(0.30, 0.49, 0.65), 0.46 * shade);
	vec3 crest = mix(packed, vec3(0.96, 0.99, 1.0), 1.0 - smoothstep(0.003, 0.009, d));
	float y = rock_edge.y;
	float strata = 0.42 + 0.15*sin(y*0.035) + 0.095*sin(y*0.097) + 0.04*cos(y*0.43);
	float edge = smoothstep(0.0,0.28,d)*strata;
	float coverage = smoothstep(edge-0.06,edge+0.03,rock_edge.x+0.04);
	float bevel = smoothstep(edge,edge+0.18,rock_edge.x);
	COLOR = vec4(crest*mix(0.73,1.0,max(bevel,ice)),stone.a*coverage);
}
