shader_type canvas_item;
render_mode unshaded;

// Coordinates are in snow pixels, increasing downstream. The first
// crest follows the actual takeoff from the float to the other bank.
uniform float phase;
uniform float strength;
uniform float front;
uniform vec2 span;
uniform vec2 drop;

float spray(vec2 p) {
	vec3 r = fract(p.xyx * vec3(0.1099, 0.1027, 0.0973));
	r += dot(r, r.yzx + 23.79);
	return fract((r.x + r.y) * r.z);
}

float eddy(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(spray(i), spray(i + vec2(1, 0)), f.x),
			mix(spray(i + vec2(0, 1)), spray(i + 1.0), f.x), f.y);
}

void fragment() {
	vec2 p = vec2(1.0 - UV.x, UV.y) * span;
	float x = p.x;
	float t = clamp((x - 74.0) / 680.0, 0.0, 1.0);
	float arc = t * (1.0 - t) * 4.0;
	float lip = smoothstep(653.0, 829.0, x);
	float crest = 173.0 + drop.x * t - 101.0 * arc
		+ drop.y * smoothstep(754.0, span.x, x);
	float stream = x - phase * 704.0;
	float curl = sin(stream * 0.042 + phase * 5.0) + sin(stream * 0.093 - phase * 3.0);
	float y = p.y - crest + curl * 1.8;
	float swell = eddy(vec2(stream * 0.013, y * 0.073 + 0.83 * phase));
	float width = 28.0 + 26.0 * arc + 12.0 * lip;
	float churn = eddy(vec2(stream * 0.033, y * 0.164 + swell * 2.8));
	float lace = eddy(vec2(stream * 0.079, y * 0.37 + 1.3 * churn));
	float bubbles = eddy(vec2((x - phase * 491.0) * 0.173, y * 0.24 - phase * 5.8));
	float body = y / width + 0.38 * (swell - 0.52) + 0.22 * (churn - 0.5);
	float rim = 1.0 - smoothstep(0.03, 0.33, abs(body + 0.08));
	float white = rim * (0.44 + 0.68 * lace) + smoothstep(0.69, 1.0, churn + 0.26 * lace);
	float foam = smoothstep(0.57, 0.96, bubbles + 0.27 * churn);
	float sheet = smoothstep(-0.33, -0.02, body) * (1.0 - smoothstep(0.09, 1.08, body));
	vec3 water = mix(vec3(0.025, 0.30, 0.52), vec3(0.19, 0.81, 0.90), swell + 0.16 * arc);
	water = mix(water, vec3(0.85, 0.98, 1.0), clamp(white + 0.36 * foam, 0.0, 1.0));
	float mist = (1.0 - smoothstep(0.19, 0.94, abs(body))) * foam * (0.83 + 0.33 * lip);
	float wake = smoothstep(0.0, 56.0, x) * (1.0 - smoothstep(span.x - 135.0, span.x, x));
	float rise = 1.0 - smoothstep(front - 87.0, front, x + 23.0 * churn);
	float depth = 0.63 + 0.26 * white + 0.14 * lace;
	COLOR = vec4(water + vec3(0.31, 0.29, 0.26) * mist,
		clamp(sheet * depth + mist + rim * 0.38, 0.0, 0.95) * strength * wake * rise);
}
