shader_type canvas_item;

uniform int fitting;
uniform float charge = 0.0;
uniform float load = 0.0;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 atlas = vec2(3.0, 2.0);
	vec2 cell = vec2(float(fitting % 3), floor(float(fitting) / 3.0));
	vec2 p = UV * atlas - cell;
	float glow = 0.0;
	float t = TIME;
	if (fitting == 0) {
		// Draw the two boards closer together without lifting the base.
		float lid = (1.0 - smoothstep(0.61, 0.82, p.y)) *
				(1.0 - smoothstep(0.31, 0.4, abs(p.x - 0.5)));
		p.y -= load * lid * 0.084;
		glow = smoothstep(0.3, 0.4, abs(p.x - 0.5)) * (1.0 - smoothstep(0.67, 0.81, p.y));
	} else if (fitting == 1) {
		glow = 1.0 - smoothstep(0.045, 0.15, length((p - vec2(0.648,0.166)) * vec2(0.58,1.0)));
	} else if (fitting == 2) {
		float windows = smoothstep(0.44,0.55,p.y) * (1.0 - smoothstep(0.68,0.76,p.y));
		float mouth = 1.0 - smoothstep(0.012,0.048,
				abs(p.y - 0.46 - 0.49 * abs(p.x-0.55)));
		glow = (windows + mouth) * (0.48 + sin(17.0*p.x-t*6.0)*0.13);
	} else if (fitting == 3) {
		float sail = smoothstep(0.29,0.91,p.x);
		float slack = 1.0 - load;
		p.x += sail * 0.35 * slack;
		p.y -= sail * (0.025 * sin(t*4.5 - p.x*10.0) + load * 0.045 + slack * 0.23);
		p.x -= sail * (0.012 + 0.01 * sin(t*4.5 - p.x*10.0));
	} else if (fitting == 4) {
		glow = 1.0 - smoothstep(0.03,0.14,length(p - vec2(0.9,0.45)));
	} else {
		glow = 1.0 - smoothstep(0.095,0.265,length(p - vec2(0.51,0.5)));
	}
	vec4 piece = texture(TEXTURE, (cell + clamp(p, vec2(0.003), vec2(0.997))) / atlas);
	vec3 halo = fitting == 2 ? vec3(0.4, 0.81, 1.0) : vec3(1.0, 0.71, 0.3);
	vec3 base = piece.rgb * tint.rgb;
	if (fitting == 3) {
		float silk = smoothstep(0.235, 0.39, p.x);
		float body = max(0.0, piece.r - piece.b);
		base = mix(base, vec3(0.08,0.39,0.59) + 0.64 * piece.g, silk * smoothstep(0.13,0.25,body));
		halo = vec3(0.28, 0.94, 1.0);
		glow = 0.78 * silk;
	}
	vec3 fill = base + (vec3(1.0) - base) * halo * glow * charge * (0.53 + sin(t*3.2)*0.04);
	COLOR = vec4(fill, piece.a * tint.a);
}
