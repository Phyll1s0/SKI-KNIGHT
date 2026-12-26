shader_type canvas_item;

uniform int kind;
uniform vec2 tile_origin;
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
	} else if (kind == 2 || kind == 6 || kind == 10 || kind == 14) {
		float edge = smoothstep(0.46, 0.95, p.x) * (1.0 - smoothstep(0.29, 0.60, p.y));
		p.y += edge * (0.015 * sin(p.x * 14.0 - t * 3.5) + 0.024 * wave);
	} else if (kind == 9 || kind == 7) {
		float cloth = smoothstep(0.17, 0.51, p.y) * (1.0 - smoothstep(0.56, 0.74, p.y));
		p.y += cloth * sin(p.x * 9.0 - t * 2.0) * 0.009;
	}
	vec2 q = (clamp(p, vec2(0.009), vec2(0.991)) + tile_origin) / atlas;
	vec4 ink = texture(TEXTURE, q) * tint;
	// Only warm lamp glass and coals breathe, never the outline of the sprite.
	if (kind == 0 || kind == 3 || kind == 5 || kind == 6 || kind == 9 || kind == 13 || kind == 17) {
		float flame = smoothstep(0.14, 0.42, ink.r - ink.b) * smoothstep(0.52, 0.72, ink.r);
		ink.rgb += vec3(1.0, 0.64, 0.22) * flame * (0.17 + 0.08 * sin(4.0 * t) + 0.05 * wave);
	}
	COLOR = ink;
}
