extends "res://scripts/effects/BellMetal.gd"

# The spring above and the moving tassel below belong to one axle.
var _side: int
var _bronze: Sprite2D
var _plate: Sprite2D
var _clapper: Vector2
var _lit := false
var _last := 3.0
var _way := 1.0
var _age := 0.0
var _spring := 0.0


func hang(index: int, space: float, lit: bool) -> void:
	_side = index
	_lit = lit
	_plate = cast(SPRING, 41, Vector2(0, 7), Vector2(0.5, 1), 1)
	_spring = _plate.scale.y
	var length := space - 67.0
	_bronze = cast(BELLS[index], length, Vector2(0, 44), Vector2(0.5, 0.07))
	_clapper = Vector2(0, length * 0.78)
	_pose()


func knot() -> Vector2:
	return position + _bronze.position + _clapper.rotated(_bronze.rotation)


func ring(way: float) -> void:
	_way = way
	_last = 0.0
	_lit = true


func advance(dt: float) -> void:
	_age += dt
	_last = minf(_last + dt, 3)
	_pose()


func _pose() -> void:
	var kick := sin(_last * 10) * exp(-_last * 2.07)
	_bronze.rotation = -_way * kick * 0.56 + sin(_age * 2.7 + _side * 1.3) * 0.043
	_bronze.modulate = Color(1.14, 1.07, 1.0) if _lit else Color("#c5d2de")
	_plate.scale.y = _spring * (1.0 - 0.59 * sin(minf(1, _last / 0.31) * PI))
	_plate.modulate = Color.WHITE.lerp(TINT[_side], 0.49 if _lit else 0.12)
	queue_redraw()


func _draw() -> void:
	var here := knot() - position
	var tint: Color = TINT[_side]
	draw_line(Vector2(0, 3), Vector2(0, 50), Color("#37232a"), 13, true)
	draw_line(Vector2(-1, 3), Vector2(-1, 50), Color("#c29154"), 6, true)
	draw_line(Vector2(-2, 3), Vector2(-2, 48), Color("#ffd492"), 1.65, true)
	var pulse := 0.43 if _lit else 0.26 + 0.07 * sin(_age * 4.2)
	Glow.glow(self, here, Vector2(58, 58), Color(tint, pulse))
	Glow.glow(self, Vector2(0, -21), Vector2(86, 46), Color(tint, pulse))
	if _last < 0.92:
		draw_arc(here, 10 + _last * 115, 0, TAU, 64, Color(tint, 0.86 * (0.92 - _last)), 2, true)
		for n in 13:
			var p := Vector2.UP.rotated(cos(n * 2.4) * 1.52) * (46 + n * 12) * _last
			p.y += 140 * _last * _last
			draw_circle(here + p, 1.5, Color(tint, 1 - _last))
