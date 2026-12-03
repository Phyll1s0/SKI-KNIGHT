shader_type canvas_item;

void fragment() {
	vec2 cell = fract(UV * vec2(4.0, 3.0));
	float side = min(cell.x, 1.0 - cell.x);
	COLOR.a *= smoothstep(0.085, 0.25, side);
}
