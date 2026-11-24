shader_type canvas_item;

uniform vec2 tile_size = vec2(640.0);
varying vec2 survey_xy;
varying vec4 rock_tint;

void vertex() {
	survey_xy = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	rock_tint = COLOR;
}

void fragment() {
	vec2 p = survey_xy / tile_size;
	// Fold before sampling: neither the plate border nor the opposite edge enters the join.
	p += 0.065 * sin(p.yx * vec2(2.1, 1.4));
	vec2 fold = 1.0 - abs(mod(p, 2.0) - 1.0);
	vec2 uv = mix(vec2(0.022), vec2(0.978), fold);
	COLOR = rock_tint * texture(TEXTURE, uv);
}
