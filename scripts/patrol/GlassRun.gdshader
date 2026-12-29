shader_type canvas_item;

// A few separate thawing points, with a short splash at the waterline.
void fragment() {
	vec2 span = COLOR.rg;
	float lane = floor(span.x * 8.0);
	float seed = fract(lane * 0.617 + 0.12);
	float t = fract(TIME * (0.72 + 0.48 * seed) + seed);
	float x = abs(fract(span.x * 8.0) - (0.26 + seed * 0.48));
	float y = 0.25 + 0.75 * t * t;
	float bead = length(vec2(x * 12.0, (span.y - y) * 18.0));
	float mist = length(vec2((x - t * 0.31) * 19.0, (1.0 - span.y) * 32.0));
	float splash = (1.0 - smoothstep(0.35, 1.0, mist)) * (1.0 - smoothstep(0.0, 0.35, t));
	float shine = 1.0 - smoothstep(0.25, 1.0, bead);
	COLOR = vec4(0.63 + 0.35 * shine, 0.96, 1.0, max(shine, splash) * 0.88);
}
