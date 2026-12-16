shader_type canvas_item;
uniform vec4 frost : source_color = vec4(0.49, 0.89, 1.0, 1.0);
uniform float focus = 0.0;
uniform float spark = 0.0;

uniform vec2 visor;
varying vec4 wash;

void vertex() {
	wash = COLOR;
}

void fragment() {
	vec4 ink = texture(TEXTURE, UV);
	// Cull the skin and cloth tones, but keep the scarf's distinct winding silhouette.
	float val = dot(ink.rgb, vec3(0.28, 0.56, 0.16));
	vec2 cell = fract(UV * vec2(12.0, 5.0));
	float rim = clamp(ink.a - texture(TEXTURE, UV + TEXTURE_PIXEL_SIZE * vec2(0., -4.)).a, 0., 1.);
	float sash = smoothstep(0.17, 0.40, ink.r - ink.b);
	float pulse = smoothstep(0.42, 0.76, val) * (1.0 - smoothstep(0.02, 0.33, cell.y));
	float vein = 0.5 + 0.5 * sin(cell.x*15. + cell.y*21. - TIME * 5.);
	vec3 ice = mix(vec3(0.025,0.054,0.117), frost.rgb, val * val * 0.94);
	ice = mix(ice, vec3(0.92,0.98,1.0), rim*0.81 + pulse*0.16);
	ice = mix(ice, vec3(0.78,0.90,1.0) + frost.rgb*vein, sash * 0.94);
	ice += frost.rgb * (0.05*vein + focus * val * 0.84);
	// The hood stays empty, even when the mirror copies a turn towards the viewer.
	vec2 face = (cell * vec2(256.,208.) - visor) / vec2(15.5,15.);
	float bevel = max(abs(face.x - 0.15*face.y), abs(face.y) + 0.33*abs(face.x+0.1));
	float mask = 1.0 - smoothstep(0.73,1.02,bevel);
	float glint = (1.0 - smoothstep(0.0,0.11,abs(face.y + 0.23 + 0.22*face.x))) * smoothstep(-0.76,0.70,face.x);
	vec3 dusk = vec3(0.015,0.033,0.072) + frost.rgb * (0.065 + 0.12*abs(face.x) + 0.6*glint);
	ice = mix(ice, dusk, mask);
	COLOR = wash * vec4(mix(ice, vec3(1.), spark), ink.a);
}
