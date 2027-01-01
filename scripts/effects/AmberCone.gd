extends Node2D

const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const SKIN := Color("#633223")
const AMBER := Color("#ffa122")
const LIGHT := Color("#fff495")
const SHADE := Color("#833020")


func _draw() -> void:
	Wash.glow(self, Vector2.ZERO, Vector2(64, 84), Color(1, 0.51, 0.13, 0.51))
	draw_set_transform(Vector2.ZERO, 0, Vector2(0.78, 1))
	draw_circle(Vector2.ZERO, 26, SKIN, true, -1.0, true)
	draw_circle(Vector2.ZERO, 24, AMBER, true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
	# Overlapping scales, broad at the stem, tight around the resin drop.
	for row in range(5, -1, -1):
		var span: int = [2, 3, 4, 3, 2, 1][row]
		for column in span:
			var side := float(column) - 0.5 * (span - 1)
			var origin := Vector2(10.3 * side, row * 8.0 - 22 - absf(side))
			var tuft := PackedVector2Array([origin + Vector2(-6,-2), origin + Vector2(5.4,-2.7),
				origin + Vector2(6,3), origin + Vector2(1 + 2 * side,10), origin + Vector2(-6,3)])
			draw_polygon(tuft, PackedColorArray([SKIN, SHADE, AMBER, LIGHT, Color("#ce551e")]))
			draw_polyline(PackedVector2Array([tuft[2],tuft[3],tuft[4]]), Color("#673027"), 1.1, true)
			draw_line(tuft[4], tuft[3] + Vector2.UP, Color("#ffed94"), 1.05, true)
	draw_line(Vector2(-1, -26), Vector2(3,-31), SKIN, 4.2, true)
	draw_circle(Vector2(1, 27), 3.8, AMBER, true, -1.0, true)
	draw_circle(Vector2(0, 26), 1.5, LIGHT, true, -1.0, true)
