shader_type canvas_item;
render_mode unshaded;

// UV follows the snow surface. The band dissolves into the original stone
// at both ends, leaving a thin, unbroken crust for the skis.
uniform float bearing = 1.0;
uniform float rise = 0.0;

void fragment() {
	vec2 p = UV;
	float water = TIME * 0.78;
	float bend = sin(17.0 * p.x - water * bearing + p.y * 3.1);
	float crest = sin(37.0 * p.x + 1.1 * bend + 3.0 * water);
	float ray = pow(max(0.0, sin(110.0 * p.x + 2.3 * p.y + bend)), 2.0);
	float surface = p.y - 0.024 * crest * (rise + 0.12);
	float fringe = smoothstep(0.0, 0.14, p.x) * (1.0 - smoothstep(0.82, 1.0, p.x));
	float weight = fringe * smoothstep(0.012, 0.13, surface) * (1.0 - smoothstep(0.52, 1.0, surface));
	vec3 tint = mix(vec3(0.09, 0.61, 0.75), vec3(0.035, 0.15, 0.32), smoothstep(0.0, 0.72, p.y));
	tint += (0.7 + rise) * vec3(0.14, 0.26, 0.30) * (0.35 * ray + 0.18 * bend + 0.24 * crest);
	float frost = 1.0 - smoothstep(0.004, 0.024, abs(surface - 0.076));
	tint += vec3(0.71, 0.93, 1.0) * frost;
	COLOR = vec4(tint, weight * 0.86);
}
