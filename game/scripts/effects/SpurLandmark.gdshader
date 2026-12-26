shader_type canvas_item;

uniform int kind;
uniform vec2 tile_origin;
uniform float charge = 0.0;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	// Use atlas-local coordinates: idle movement must not bend the foundation.
	vec2 atlas = vec2(3.0, 2.0);
	vec2 p = UV * atlas - tile_origin;
	float t = TIME + float(kind) * 1.9;
	float wave = sin(t * 1.93);
	if (kind == 0 || kind == 17) {
		// The mail sling and the basket hang from a fixed eye.
		float rope = smoothstep(0.65, 0.73, p.x) * smoothstep(0.22, 0.51, p.y);
		p.x += rope * (p.y - 0.23) * wave * 0.053;
	} else if (kind == 8) {
		float pendulum = (1.0 - smoothstep(0.093, 0.18, abs(p.x - 0.5))) * smoothstep(0.60, 0.72, p.y);
		p.x += pendulum * (p.y - 0.62) * sin(t * 2.8) * 0.23;
	} else if (kind == 18) {
		// The wheel and chains move above a stationary stone pier.
		float arm = clamp((p.x - 0.528) * 3.35, -1.0, 1.0);
		float hanger = smoothstep(0.078, 0.175, abs(p.x - 0.528));
		float balance = (charge - 1.0) * 0.047 + wave * 0.003;
		p.y += hanger * arm * balance * (1.0 - smoothstep(0.675, 0.747, p.y));
	} else if (kind == 2 || kind == 6 || kind == 10 || kind == 14 || kind == 19) {
		float edge = smoothstep(0.46, 0.95, p.x) * (1.0 - smoothstep(0.29, 0.60, p.y));
		p.y += edge * (0.015 * sin(p.x * 14.0 - t * 3.5) + 0.024 * wave);
	} else if (kind == 9 || kind == 7) {
		float cloth = smoothstep(0.17, 0.51, p.y) * (1.0 - smoothstep(0.56, 0.74, p.y));
		p.y += cloth * sin(p.x * 9.0 - t * 2.0) * 0.009;
	}
	vec2 q = (clamp(p, vec2(0.009), vec2(0.991)) + tile_origin) / atlas;
	vec4 ink = texture(TEXTURE, q) * tint;
	// Only warm lamp glass and coals breathe, never the outline of the sprite.
	if (kind == 18) {
		float sun = 1.0 - smoothstep(0.045, 0.109, distance(p, vec2(0.528, 0.268)));
		ink.rgb += vec3(1.0, 0.72, 0.34) * charge * sun;
	} else if (kind == 20) {
		vec2 eye = p - vec2(0.504, 0.347);
		float glass = 1.0 - smoothstep(0.160, 0.177, length(eye));
		float ray = 1.0 - smoothstep(0.0, 0.049, abs(eye.x + eye.y * 0.52 - sin(t) * 0.22));
		ink.rgb += vec3(0.7, 0.94, 1.0) * (0.36 * ray + charge) * glass;
	} else if (kind == 0 || kind == 3 || kind == 5 || kind == 6 || kind == 9 || kind == 13 || kind == 17 || kind == 22 || kind == 23) {
		float flame = smoothstep(0.14, 0.42, ink.r - ink.b) * smoothstep(0.52, 0.72, ink.r);
		ink.rgb += vec3(1.0, 0.64, 0.22) * flame * (0.17 + 0.08 * sin(4.0 * t) + 0.05 * wave);
	}
	COLOR = ink;
}
