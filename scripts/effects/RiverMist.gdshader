shader_type canvas_item;
render_mode unshaded;

// The streams leave the two lips of the aqueduct and meet over the
// regulator. Passing the phase in from the hill keeps a reversal continuous.
uniform float phase;
uniform float head : hint_range(0.0, 1.0);
uniform float gap : hint_range(0.0, 0.4);
uniform float sun : hint_range(0.0, 1.0);

float bead(vec2 p) {
	vec3 a = fract(p.xyx * vec3(0.1031, 0.11369, 0.13787));
	a += dot(a, a.yzx + 19.19);
	return fract((a.x + a.y) * a.z);
}

float rill(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(bead(i), bead(i + vec2(1.0, 0.0)), f.x),
			mix(bead(i + vec2(0.0, 1.0)), bead(i + 1.0), f.x), f.y);
}

void fragment() {
	vec2 uv = UV;
	float y = uv.y;
	float side = sign(uv.x - 0.5);
	float swell = rill(vec2(side + y * 3.0 - phase * 1.8, phase * 0.75)) - 0.5;
	float space = mix(gap, 0.049 + 0.017 * head, pow(y, 0.86 + 0.5 * head));
	space += 0.045 * swell * sin(3.1416 * y);
	float w = 0.042 + 0.082 * y + 0.035 * head + 0.026 * swell;
	float x = (abs(uv.x - 0.5) - space) / w;
	float t = phase + 2.1 * side;
	float grain = rill(vec2(x * 8.0, y * 3.6 - t * 3.3));
	float thread = rill(vec2(x * 20.0 + 1.88 * grain, y * 4.4 - t * 3.4));
	float spray = rill(vec2(x * 19.0, y * 16.0 - t * 11.0));
	float lace = abs(x) - (grain - 0.5) * 0.42 - (thread - 0.5) * 0.47;
	float body = 1.0 - smoothstep(0.66, 1.14, lace);
	float foam = max(smoothstep(0.73, 1.0, y), 1.0 - smoothstep(0.0, 0.19, y));
	float film = smoothstep(0.52, 0.92, grain * 0.57 + thread * 0.66);
	vec3 shade = mix(vec3(0.02,0.28,0.45), vec3(0.09,0.61,0.76), 0.28 + head * 0.58);
	shade += vec3(0.09,0.14,0.16) * grain * 2.3;
	vec3 sunlit = mix(vec3(0.49,0.86,0.96), vec3(1.0,0.83,0.49), sun * 0.72);
	float ripple = max(0.0, (thread - 0.45) * (0.61 + spray));
	float sheen = ripple + 0.31 * film + foam * (0.26 + 0.71 * spray);
	vec3 water = mix(shade, sunlit, clamp(sheen, 0.0, 1.0));
	water += vec3(0.34,0.33,0.31) * smoothstep(0.87, 1.04, spray * 0.54 + sheen * 0.52);
	float haze = (1.0 - smoothstep(0.7, 2.6, lace)) * (0.13 + foam * 0.37);
	float foam_dust = smoothstep(0.59, 0.93, spray + 0.1 * thread);
	water += vec3(0.21,0.2,0.18) * foam_dust;
	float alpha = body * (0.64 + 0.27 * sheen) + haze;
	alpha += (1.0 - smoothstep(0.34, 0.49, abs(uv.x - 0.5))) * foam_dust * y * y * 0.56;
	alpha *= smoothstep(0.0, 0.038, y) * (1.0 - smoothstep(0.86, 1.0, y));
	COLOR = vec4(water, clamp(alpha, 0.0, 0.97));
}
