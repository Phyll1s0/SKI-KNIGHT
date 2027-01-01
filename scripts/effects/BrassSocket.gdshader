shader_type canvas_item;

// One physical opening for the copper lens. The sun's spokes and the
// bezel are part of the painting and stay fixed as the leaves close.
uniform vec2 pin;
uniform float scale_px;
uniform float fitted;
uniform bool furnace;
varying vec2 panel;
varying vec4 light;

void vertex() {
	panel = VERTEX * scale_px - pin;
	light = COLOR;
}

vec3 coals(vec2 p, float depth) {
	float roll = TIME * 3.4 + sin(p.x * 0.4 - TIME * 1.8);
	float bed = p.y + sin(p.x * 0.73 + roll) * 2.6 + sin(p.x * 0.19 - roll) * 3.2;
	float grate = smoothstep(1.5, 2.4, abs(mod(p.x, 8.0) - 4.0));
	float flame = smoothstep(-9.0, 16.0, bed) * mix(0.22, 1.0, grate);
	float glow = (flame * (0.85 + 0.13 * sin(roll)) + depth * 0.32) * (0.79 + fitted);
	return vec3(0.115, 0.075, 0.10) + vec3(1.53, 0.47, 0.06) * glow
			+ vec3(0.08, 0.34, 0.08) * glow * glow;
}

void fragment() {
	float r = length(panel);
	float radius = furnace ? 27.5 : 21.2;
	float width = max(fwidth(r), 0.75);
	if (r < radius + width) {
		vec2 n = panel / max(r, 0.01);
		float a = atan(n.y, n.x + 0.0001);
		float fall = dot(n, vec2(0.38, 0.86));
		float d = radius - r;
		float bevel = smoothstep(0.0, 2.4, d);
		vec3 copper = vec3(0.91, 0.54, 0.22) * (0.76 - fall * (0.56 - bevel));
		float stud = smoothstep(0.93, 1.0, cos(a * 8.0)) * (1.0 - smoothstep(0.7, 1.6, abs(d - 1.7)));
		copper += vec3(0.70, 0.53, 0.33) * stud;
		vec3 core;
		if (furnace) {
			core = coals(panel, smoothstep(17.0, 25.0, r));
		} else {
			float blade = fract((a + r * 0.067 + fitted * 0.57) * 1.27324);
			float gleam = smoothstep(0.0, 0.15, blade) * (1.0 - smoothstep(0.23, 0.43, blade));
			core = mix(vec3(0.09, 0.10, 0.17), vec3(0.67, 0.39, 0.19),
					(gleam * 0.79 + blade * 0.52) * (0.76 + fall * 0.34));
			COLOR.a *= smoothstep(12.1, 12.1 + width, r + fitted * 10.0);
		}
		vec3 metal = mix(copper, core, smoothstep(2.85, 2.85 + width, d));
		COLOR.rgb = mix(COLOR.rgb, metal * light.rgb, smoothstep(-width, 0.55, d));
	}
}
