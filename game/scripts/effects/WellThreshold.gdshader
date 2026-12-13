shader_type canvas_item;

// Sample the destination through the dark interior of the painted arch.
// The frame, snow line and transparent corners keep their original silhouette.
uniform sampler2D destination : source_color, filter_linear, repeat_disable;
uniform vec2 sight;
uniform float focus : hint_range(0, 1);
uniform float glance : hint_range(-1, 1);

void fragment() {
	vec2 cell = vec2(fract(UV.x * 3.0), UV.y);
	vec2 rel = (cell - vec2(0.5, 0.66)) / vec2(0.39, 0.50);
	float night = 1.0 - smoothstep(0.045, 0.16, dot(COLOR.rgb, vec3(0.25, 0.55, 0.20)));
	float hollow = night * (1.0 - smoothstep(0.25, 0.55, length(rel)));
	vec2 ray = sight + vec2(rel.x + glance * 0.07, rel.y) * vec2(0.275, 0.29);
	vec3 distant = texture(destination, ray).rgb;
	COLOR.rgb = mix(COLOR.rgb, distant, hollow * (0.47 + 0.32 * focus));
}
