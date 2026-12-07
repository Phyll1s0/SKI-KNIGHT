shader_type canvas_item;

uniform float span;
varying vec2 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	// Scuffed powder rises over the base; the shadow diffuses downslope.
	float x = local.x;
	float weight = max(0.0, 1.0 - x*x/(span*span));
	float edge = -weight * (2.2 + 1.3*sin(x*0.24) + 0.64*cos(x*0.87));
	float cast = 1.0 - smoothstep(0.0, 8.0 * weight + 0.01, local.y);
	float dust = 1.0 - smoothstep(edge, 1.3, local.y);
	float opacity = smoothstep(edge-0.6, edge+0.5, local.y) * weight;
	vec3 shade = mix(vec3(0.16,0.32,0.50), vec3(0.94,0.98,1.0), dust);
	COLOR *= vec4(shade, opacity * mix(cast*0.58,0.96,dust));
}
