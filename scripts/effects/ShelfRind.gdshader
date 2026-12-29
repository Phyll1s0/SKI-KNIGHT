shader_type canvas_item;

uniform vec2 cells;
uniform float seed_phase;
varying vec2 at;
void vertex() {
	at = VERTEX / cells + 0.5;
}
void fragment() {
	float t = min(at.x, 1.0 - at.x);
	float x = at.x * cells.x * 0.17 + seed_phase;
	float depth = 0.18 + smoothstep(0.0, 0.18, t) * (0.64 + 0.10 * sin(x * 0.22) + 0.07 * sin(x) + 0.035 * cos(x * 3.4));
	COLOR.a *= 1.0 - smoothstep(depth - 0.12, depth, at.y);
	COLOR.rgb = mix(COLOR.rgb, vec3(0.92,0.98,1.0), 0.82 * (1.0 - smoothstep(0.0,0.085,at.y)));
}
