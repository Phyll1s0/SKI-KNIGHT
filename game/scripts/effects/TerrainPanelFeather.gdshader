shader_type canvas_item;

void fragment() {
	vec2 edge = min(UV, 1.0 - UV);
	COLOR.a *= smoothstep(0.0, 0.14, edge.x) * smoothstep(0.0, 0.21, edge.y);
}
