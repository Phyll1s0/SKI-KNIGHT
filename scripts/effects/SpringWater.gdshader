shader_type canvas_item;
render_mode unshaded;

// Each column rises from one of the three copper mouths. The leftward
// drift grows with height so it curls towards the pressure wheel.
uniform vec2 extent;
uniform float clock;
uniform float boost;
uniform float flow;

float bubble(vec2 index) {
	vec3 x = fract(index.xyx * vec3(0.163, 0.251, 0.097));
	x += dot(x, x.zxy + 28.18);
	return fract((x.x + x.z) * x.y);
}

float spray(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(bubble(cell), bubble(cell + vec2(1, 0)), f.x),
		mix(bubble(cell + vec2(0,1)), bubble(cell + 1.0), f.x), f.y);
}

void fragment() {
	vec2 p = UV * extent;
	float y = extent.y - p.y - 10.0;
	float h = clamp(y / (extent.y - 29.0), 0.0, 1.0);
	float x = p.x - 137.0 + 46.0 * h * h;
	float rush = y - 468.0 * clock;
	float curl = spray(vec2(x * 0.048, rush * 0.047));
	float beads = spray(vec2(x * 0.37 - curl, rush * 0.164));
	float veil = spray(vec2(x * 0.209 + clock * 0.45, rush * 0.026 + 1.9 * curl));
	float depth = 0.0;
	float shine = 0.0;
	for (int nozzle = -1; nozzle <= 1; nozzle++) {
		float n = float(nozzle);
		float mid = n * (23.8 + 23.0 * h) + (1.0 + 12.0 * h) * sin(0.039 * rush + n * 2.39);
		float height = (extent.y - 46.0 - 36.0 * abs(n) + 12.0 * sin(7.7 * clock + n * 2.1)) * flow;
		float v = clamp(y / max(1.0, height), 0.0, 1.0);
		float mist = smoothstep(height - 53.0, height + 12.0, y + 32.0 * (beads - 0.5));
		float radius = 8.0 + 13.0 * h + 12.0 * v * v * v + 5.0 * boost;
		float side = abs(x - mid) / radius + (curl - 0.5) * (0.43 + h);
		float rim = y + abs(n) * 6.75;
		float core = (1.0 - smoothstep(0.66, 1.20, side)) * smoothstep(-2.2, 0.0, rim);
		float froth = smoothstep(0.52, 0.95, 0.55 * beads + 0.65 * veil + 0.16 * side - 0.25 + 0.48 * v * v);
		depth = max(depth, core * (1.0 - mist));
		shine = max(shine, (0.72 * core + 0.28 * smoothstep(0.0, 30.0, rim)) * (1.0 - smoothstep(1.1, 1.6, side)) * froth * (1.0 - mist));
	}
	float wet = smoothstep(-10.0, -8.0, y) * flow;
	vec3 water = mix(vec3(0.015, 0.38, 0.53), vec3(0.29, 0.90, 1.0), 0.55 * veil + 0.54 * curl);
	COLOR = vec4(mix(water, vec3(0.96, 1.0, 1.0), shine), wet * clamp(depth * 0.70 + shine * 0.79,0.0,1.0));
}
