extends Node2D

# Each wing folds on the spine of the envelope. The far wing leads the near
# one by a little so a bird is never edge-on for an entire downstroke.
const SEAL := Color("#b93231")
const THREAD := Color("#ffbd69")
const LIT := Color("#fff8d8")
const BLUE := Color("#7e99ba")
const FOLD := Color("#c5cbd6")
const INK := Color("#44394d")
var _beat := 0.0
var _open := 1.0


func pose(at: Vector2, phase: float, pitch: float, spread := 1.0) -> void:
	position = at
	rotation = pitch
	_beat = phase
	_open = spread
	queue_redraw()


func _facet(a: Vector2, b: Vector2, c: Vector2, first: Color, last: Color) -> void:
	if absf((b - a).cross(c - a)) > 0.12:
		draw_polygon(PackedVector2Array([a, b, c]),
				PackedColorArray([first, last, first.lerp(last, 0.45)]))


func _wing(front: bool) -> void:
	var wave := sin(_beat + (0.0 if front else 0.47))
	var lift := lerpf(0.8 + wave * 0.068, 0.36 + 0.69 * wave, _open)
	var reach := 1.0 if front else 0.72
	var root := Vector2(7, -2)
	var shoulder := Vector2(-6 if front else 0, -3 - lift * reach * 14)
	var spread := 0.64 + _open * 0.36
	var tip := Vector2(-30 + (0 if front else 19) + 3 * cos(_beat) * _open, -4 - 33 * lift * reach * spread)
	var fan := Vector2(-20 if front else -12, -1 - 9 * lift)
	var shade := FOLD if front else BLUE
	var paper := LIT if front else Color("#e1e3dd")
	var joint := shoulder.lerp(tip, 0.63)
	_facet(root, shoulder, fan, paper, shade)
	_facet(fan, shoulder, tip, shade, paper)
	_facet(fan.lerp(tip, 0.74), joint, tip, SEAL, Color("#f87743"))
	draw_line(root, shoulder, paper, 1.0, true)
	draw_line(shoulder, tip, paper, 1.0, true)
	draw_line(fan, shoulder, BLUE, 0.6, true)


func _draw() -> void:
	_wing(false)
	var sway := cos(_beat - 0.4) * (0.7 + _open * 2.0)
	var hitch := Vector2(-12, 1)
	for i in [-1, 1]:
		var end := Vector2(-37 + i * 5, sway + i * 8)
		_facet(hitch, end, Vector2(2, -1), SEAL, THREAD)
		draw_line(hitch, end, SEAL, 1.25, true)
	var brow := Vector2(15, -9)
	var chin := Vector2(16, -3)
	var point := Vector2(25, -6)
	var back := Vector2(-16, -1)
	var breast := Vector2(6, 5)
	_facet(brow, chin, point, INK, THREAD)
	_facet(breast, back, brow, LIT, BLUE)
	_facet(breast, brow, chin, LIT, Color("#fff1be"))
	draw_line(back, breast, INK, 1.1, true)
	draw_line(brow, chin, SEAL, 2.3, true)
	draw_line(chin, breast, SEAL, 1.4, true)
	draw_circle(Vector2(12, -5.2), 1.2, INK, true, -1.0, true)
	_wing(true)
	draw_circle(Vector2(0, -0.5), 3.2, SEAL, true, -1.0, true)
	draw_arc(Vector2(0, -0.5), 2.0, 0.5, 5.6, 12, THREAD, 0.75, true)
