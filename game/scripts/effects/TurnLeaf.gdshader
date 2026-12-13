shader_type canvas_item;
render_mode unshaded;

uniform float phase : hint_range(0.0, 1.0);
uniform bool backwards;

// Two snapshots, one above the other. Reverse the geometry, not the print.
vec2 ink(vec2 page, float spread, bool reverse) {
	if (reverse) {
		page.x = 1.0 - page.x;
	}
	page.y = (clamp(page.y, 0.001, 0.999) + spread) * 0.5;
	return page;
}

void fragment() {
	vec2 p = UV;
	if (backwards) {
		p.x = 1.0 - p.x;
	}
	float x = p.x - 0.5;
	float y = p.y - 0.48;
	float sweep = sin(PI * phase);
	float edge = 0.465 * cos(PI * phase) - (0.105 * y + 0.022) * sweep;
	float fold = max(0.0001, abs(edge));
	float side = sign(edge);
	float s = clamp(abs(x) / fold, 0.0, 1.0);
	vec4 bed = texture(TEXTURE, ink(p, step(0.0, x), backwards));
	float shadow = clamp(1.0 - abs(x-edge) / (0.04 + 0.15 * sweep), 0.0, 1.0);
	bed.rgb *= 1.0 - 0.63 * shadow * shadow * sweep;

	// The bound edge stays in the gutter. The free corner rises first.
	float arc = sin(PI * s);
	vec2 paper = vec2(0.5 + 0.465 * side * (s - 0.094 * arc * sweep),
			0.48 + (y + 0.014 * sweep * s) / (1.0 + sweep * (0.033 * s + 0.051 * arc)));
	vec4 leaf = texture(TEXTURE, ink(paper, step(edge, 0.0), backwards));
	float glint = max(0.0, 1.0 - abs(s - 0.71) * 3.45);
	leaf.rgb *= 1.0 + sweep * (0.22 * arc - 0.34 * (1.0 - s));
	leaf.rgb += vec3(0.092, 0.119, 0.111) * glint * glint * sweep;
	leaf.rgb += vec3(0.58, 0.41, 0.21) * smoothstep(0.990, 1.0, s);
	float face = step(0.0, x * side) * (1.0 - smoothstep(fold - 0.0016, fold, abs(x)));
	face *= smoothstep(0.022, 0.025, paper.y) * (1.0 - smoothstep(0.916, 0.921, paper.y));
	COLOR = mix(bed, leaf, face);
}
