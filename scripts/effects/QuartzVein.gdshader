shader_type canvas_item;

// Coordinates belong to the local mineral face, not the whole texture sheet.
uniform float elapsed;
uniform float warm;
uniform float rise = 1.;
uniform vec4 bank;
varying vec2 face;

void vertex() {
	face = (UV - bank.xy) / bank.zw;
}

void fragment() {
	float facet = face.x + face.y * 0.28;
	float teeth = abs(fract(facet * 9.0 + 0.2 * sin(21.0 * facet)) - 0.5);
	float tip = face.y + teeth * 0.38;
	float open = 1.3 * rise;
	float frost = smoothstep(open - 0.13, open, tip);
	float swept = abs(fract(facet * 0.58 - elapsed * 0.24) - 0.5);
	float seam = 1.0 - smoothstep(0.0, 0.09, swept);
	float grain = smoothstep(0.30, 0.82, COLOR.b + 0.32 * COLOR.r);
	vec3 shade = vec3(0.63,0.78,0.93) + warm * vec3(0.45,0.23,0.14);
	COLOR.rgb *= shade;
	COLOR.rgb += vec3(0.94, 0.81, 0.57) * grain * (seam * (0.29 + 0.41 * warm) + frost * 0.92);
	COLOR.a *= 1.0 - smoothstep(open - .05, open + .04, tip);
}
