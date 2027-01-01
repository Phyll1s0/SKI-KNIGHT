extends Node2D

# Light bamboo ribs keep the outer primaries open between wing beats.
const INK := Color("#212038")
const QUILL := Color("#46536e")
const WHITE := Color("#fff5dc")
const SILVER := Color("#a0b3c7")
const RED := Color("#d92d2b")
const GOLD := Color("#ffcb6a")

var _clock := 0.0
var _soar := 0.0


func glide(at: Vector2, way: int, phase: float, pitch := 0.0, spread := 1.0) -> void:
	position = at
	scale.x = absf(scale.x) * way
	rotation = pitch * way
	_clock = phase
	_soar = spread
	queue_redraw()


func _feather(a: Vector2, b: Vector2, width: float, base: Color, color: Color) -> void:
	if a.distance_squared_to(b) < 0.01:
		return
	var normal := (b - a).normalized().orthogonal() * width
	var middle := a.lerp(b, 0.57)
	var side := base.lerp(color, 0.65)
	draw_polygon(PackedVector2Array([a, middle - normal, b, middle + normal]),
			PackedColorArray([base, side.darkened(0.15), color, side.lightened(0.06)]))


func _wing(front: bool) -> void:
	var phase := _clock + (0.0 if front else 0.3)
	var open := lerpf(0.84, 0.29 + 0.73 * cos(phase), _soar)
	var side := 1 if front else -1
	var root := Vector2(4, 0)
	var shoulder := Vector2(-1 + side * 10.4, -4 - 21 * open)
	var wrist := Vector2(-10 + side * 16, -3 - 36 * open)
	var tip := wrist + Vector2(-24, -26 * open + 9 * sin(phase) * _soar)
	var feather := WHITE if front else Color("#cad2d7")
	var hand := Vector2(-17 - side * 8, -5 * open)
	for i in 10:
		var t := i / 9.0
		var a := wrist.lerp(hand, t)
		var b := tip.lerp(hand + Vector2(-18, 2), t)
		b += Vector2(-11, -8 * open) * sin(PI * t)
		_feather(a, b, 3.9, Color("#242538"), QUILL if i % 2 else INK)
		_feather(a, a.lerp(b, 0.5), 3.3, feather, SILVER if front else QUILL)
	for i in 9:
		var t := i / 8.0
		var a := root.lerp(shoulder, t)
		var b := hand.lerp(wrist, t)
		_feather(a + Vector2(3, 2), b + Vector2(-6, -1), 4.6, SILVER, feather)
	draw_polyline(PackedVector2Array([root, shoulder, wrist]), feather, 4.7, true)
	for i in 3:
		_feather(shoulder.lerp(root, i * 0.23), wrist.lerp(hand, 0.2 + i * 0.19),
				2.3, feather, Color("#d6c298"))
	draw_line(shoulder, wrist, GOLD, 0.9, true)


func _ribbon(lane: int) -> void:
	var last := Vector2(-7, 2)
	var path := PackedVector2Array([last])
	for i in range(1, 20):
		var t := i / 19.0
		var wave := 1.4 * _clock - 10.0 * t + lane * 0.83
		var point := Vector2(-7 - (102 + lane * 15) * t,
				2 + (22 + lane * 13 + 12 * sin(wave)) * t)
		path.append(point)
	draw_polyline(path, Color("#692738"), 4, true)
	draw_polyline(path, RED if lane < 0 else Color("#ed6933"), 2.9, true)
	for i in [4, 15, 17]:
		draw_line(path[i], path[i + 1], GOLD, 2.6, true)


func _draw() -> void:
	_wing(false)
	_ribbon(-1)
	_ribbon(1)
	for i in 5:
		_feather(Vector2.ZERO, Vector2(-40 + 3 * i, i * 3 - 7), 4, QUILL, INK)
	var neck := PackedVector2Array([Vector2(-5, -1), Vector2(11, 1), Vector2(19, -3),
			Vector2(26, -10), Vector2(34, -13)])
	draw_polyline(neck, INK, 7.5, true)
	draw_polyline(Transform2D(0, Vector2.UP * 2) * neck, WHITE, 3.8, true)
	_feather(Vector2(-26, -3), Vector2(16, 0), 10, QUILL, WHITE)
	_feather(Vector2(-18, -4), Vector2(18, -3), 7, WHITE, Color("#ffedcf"))
	var head := Vector2(35, -13)
	_feather(head, head + Vector2(25, 0), 1.8, GOLD, INK)
	draw_circle(head, 5.4, INK, true, -1, true)
	draw_arc(head, 4, 2.97, 5.72, 12, WHITE, 3.1, true)
	draw_line(head + Vector2(-2, -4.8), head + Vector2(4, -4.1), RED, 3.4, true)
	draw_circle(head + Vector2(2.4, -0.7), 1.1, GOLD, true, -1, true)
	_wing(true)
	draw_circle(Vector2(3, 1), 5, INK, true, -1, true)
	draw_circle(Vector2(3, 1), 4, RED, true, -1, true)
	draw_arc(Vector2(3, 1), 4, 0, TAU, 16, GOLD, 1.3, true)
