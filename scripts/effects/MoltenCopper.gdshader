shader_type canvas_item;
render_mode unshaded;

// Map across the jet and down its falling arc. Time is supplied by the
// ladle so a pause arrests both the pour and the suspended chains.
uniform float elapsed;
uniform float strength;
varying vec2 sample_at;

void vertex() {
	sample_at = COLOR.rg;
	COLOR = vec4(1.);
}

void fragment() {
	float y = sample_at.y;
	float t = sqrt(.035 + y) - .187;
	float u = elapsed * 7.0 - t * 3.4;
	float roll = sin(4.*u) * .6 + .28 * sin(11.*u+3.*y) + .18 * sin(18.*u);
	float x = (sample_at.x - .5) * 90. + 14.0 * sin(t * 3.76)
			+ (1.1 + y * .86) * roll;
	float width = (10.7 - 5.0 * t + .72 * sin(2. * u)) * strength;
	float core = abs(x) / max(1.0, width);
	float flare = exp(-abs(x) * .064);
	float bright = 1. - smoothstep(.7, 1.14, core);
	float fold = .1 * roll + .52 * sin(1.3 * u);
	float hot = 1.0 - smoothstep(.02,.42, abs(x / max(width, 1.) - fold));
	vec3 light = mix(vec3(1.,.14,.016), vec3(1.,.60,.028), bright);
	light = mix(light,vec3(1.0,.94,.51), bright * (.61*hot + .36));
	float spray = (1.0 - smoothstep(.2,1.62,abs(abs(x)-width-3.1-roll*1.85)));
	float alpha = max(bright, .72 * flare + .51 * spray * smoothstep(.0,.91,y));
	COLOR = vec4(light, min(1.,alpha) * smoothstep(.1,.35,strength));
}
