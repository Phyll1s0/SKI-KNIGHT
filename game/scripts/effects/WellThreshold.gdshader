shader_type canvas_item;

// Sample the destination through the dark interior of the painted arch.
// The frame, snow line and transparent corners keep their original silhouette.
uniform sampler2D destination : source_color, filter_linear, repeat_disable;
uniform vec2 sight;
uniform vec2 grid = vec2(3.0, 1.0);
uniform vec2 center = vec2(0.5, 0.66);
uniform vec2 aperture = vec2(0.39, 0.50);
uniform vec2 field = vec2(0.275, 0.29);
uniform bool boarded = false;
uniform bool tuck_sides = false;
uniform float focus : hint_range(0, 1);
uniform float glance : hint_range(-1, 1);

void fragment() {
	vec2 cell = fract(UV * grid);
	vec2 rel = (cell - center) / aperture;
	float night = 1.0 - smoothstep(0.045, 0.16, dot(COLOR.rgb, vec3(0.25, 0.55, 0.20)));
	float hollow = night * (1.0 - smoothstep(0.25, 0.55, length(rel)));
	if (!boarded) {
		vec2 ray = sight + vec2(rel.x + glance * 0.07, rel.y) * field;
		vec3 distant = texture(destination, ray).rgb;
		COLOR.rgb = mix(COLOR.rgb, distant, hollow * (0.47 + 0.32 * focus));
	}
	if (tuck_sides) {
		COLOR.a *= smoothstep(0.085, 0.25, min(cell.x, 1.0 - cell.x));
	}
}
