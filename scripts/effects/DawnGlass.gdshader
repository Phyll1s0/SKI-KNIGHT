shader_type canvas_item;
render_mode unshaded;

// The mirror looks at the real windows above the post road. The
// waterline reflects the same crop, even while the view crosses it.
uniform float dawn : hint_range(0.0, 1.0) = 0.0;
uniform float warmth : hint_range(0.0, 1.0) = 0.0;
uniform float look = 0.0;
uniform float clock = 0.0;
uniform vec2 rider;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float edge = 1.0 - smoothstep(0.985, 1.0, r);
	float height = UV.y - 0.677;
	float water = smoothstep(0.0, 0.007, height);
	float ripple = sin(243.0 * height - 2.4 * clock + 8.0 * p.x)
			+ 0.72 * sin(517.0 * height + 4.1 * clock - 5.0 * p.x);
	float y = min(UV.y, 0.677) - max(0.0, height) * 1.6;
	vec2 uv = vec2(0.348 + look + p.x * 0.207, 0.009 + y * 1.113);
	uv += water * (0.2 + height) * vec2(0.016, 0.042) * ripple;
	vec3 village = texture(TEXTURE, uv).rgb;
	vec2 light = (uv - vec2(0.237, 0.308 - 0.105 * dawn)) * vec2(3.0, 1.0);
	float sun = length(light);
	float disk = 1.0 - smoothstep(0.048, 0.053, sun);
	float sky = (1.0 - smoothstep(0.249, 0.300, uv.y)) * smoothstep(0.56, 0.82, village.r);
	vec3 warm = village * vec3(1.08, 0.98, 0.89);
	warm += vec3(0.66, 0.30, 0.095) * exp(-6.0 * sun);
	warm += vec3(0.24, 0.115, 0.025) * warmth * smoothstep(0.12, 0.53, village.r);
	warm = mix(warm, vec3(1.95, 1.67, 1.01), disk * sky);
	warm = mix(warm, warm * vec3(0.57, 0.69, 0.80) + vec3(0.038, 0.08, 0.15), water);
	float glitter = pow(max(0.0, ripple * 0.56), 2.6) * exp(-11.0 * abs(light.x)) * water;
	warm += vec3(1.4, 0.88, 0.35) * glitter;
	float angle = atan(p.y, p.x);
	float veins = abs(sin(5.0 * angle + 0.32 * sin(9.0 * r)));
	vec3 cold = vec3(0.043, 0.102, 0.185) + vec3(0.071, 0.133, 0.207) * (1.0 - p.y);
	cold += (1.0 - smoothstep(0.013, 0.051, veins)) * 0.073 * smoothstep(0.50, 1.0, r);
	cold += village * 0.12 * (1.0 - water * 0.44);
	float sweep = 1.0 - smoothstep(dawn * 1.39 - 0.39, dawn * 1.39, r * 0.82 + UV.y * 0.18);
	vec3 lens = mix(cold, warm, sweep);
	lens *= 1.0 - 0.39 * smoothstep(0.67, 1.0, r);
	lens += vec3(0.27, 0.18, 0.10) * smoothstep(0.916, 0.965, r) * dawn;
	vec2 gap = (p * 262.5 - rider + vec2(0.0, 7.0)) / vec2(114.0, 87.0);
	float shade = 1.0 - smoothstep(0.12, 1.10, length(gap));
	COLOR = vec4(mix(lens, vec3(0.031, 0.084, 0.14), shade * 0.53), edge);
}
