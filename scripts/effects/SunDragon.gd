extends Node2D

# Each silk panel has its own bamboo frame. Parent coordinates are the
# swivel on the fourth panel. Keep the ring and the rider in world units.
const Cloth := preload("res://assets/generated/foregrounds/sun_dragon_kite.png")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const DISK := Rect2(814, 13, 488, 495)
const CLASP := Rect2(833, 518, 444, 670)
const HEAD := [Vector2(2,0),Vector2(796,0),Vector2(796,516),Vector2(91,516),Vector2(6,449)]
const FIN := [Vector2(2,480),Vector2(52,480),Vector2(97,522),Vector2(743,522),Vector2(743,1179),Vector2(2,1179)]
const LACQUER := Color("#68202a")
const GOLD := Color("#ffd066")
var _time := 0.0
var _tension := 0.0
var _warm := 0.0
var _path := PackedVector2Array()


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func fly(at: Vector2, dt: float, angle: float, pull: float, warm := 0.0) -> void:
	position = at
	_time = fposmod(_time + dt, TAU * 50)
	_tension = pull
	_warm = warm
	rotation = angle
	_path.clear()
	var a := _time * 2.4
	for i in 11:
		var x := (3 - i) * (74.0 - i * 1.88)
		var y := (sin(a - 0.66 * i) - sin(a - 1.98)) * (16 + 4 * pull) + maxf(i - 4, 0) * i * 0.45
		_path.append(Vector2(x, y))
	queue_redraw()


static func ring(canvas: CanvasItem, center: Vector2, radius: float, angle: float, warmth: float, opacity := 1.0) -> void:
	canvas.draw_set_transform(center, angle, Vector2.ONE * (radius / 213.0))
	canvas.draw_texture_rect_region(Cloth, Rect2(Vector2(-222,-212),CLASP.size), CLASP, Color(Color.WHITE, opacity))
	canvas.draw_set_transform(Vector2.ZERO)
	Wash.glow(canvas, center, Vector2.ONE * radius * 1.82, Color(1, 0.70, 0.21, (0.24 + warmth * 0.45) * opacity))


func _silk(poly: Array, hinge: Vector2, at: Vector2, width: float, turn: float, tint := Color.WHITE) -> void:
	var face := PackedVector2Array()
	var uv := PackedVector2Array()
	for p: Vector2 in poly:
		face.append(at + (p - hinge).rotated(turn) * width / 770.0)
		uv.append(p / Cloth.get_size())
	draw_polygon(face, PackedColorArray([tint]), uv, Cloth)


func _draw() -> void:
	if _path.is_empty():
		return
	var trail := _path[-1]
	for lane in [-1, 0, 1]:
		_ribbon(trail, lane)
	for i in range(1, _path.size()):
		var edge := Vector2(0, 14 - i * 0.9)
		for dir: int in [-1, 1]:
			var start := _path[i-1] + edge * dir
			var end := _path[i] + edge * dir
			draw_line(start, end, LACQUER, 4.4, true)
			draw_line(start, end, GOLD, 1.5, true)
	for i in range(_path.size() - 1, 0, -1):
		var at := _path[i]
		var turn := sin(_time * 3.1 - 0.41 * i) * (0.23 - _tension * 0.1)
		var d := 75 - i * 3.8
		var f := d * (0.86 + 0.08 * sin(_time * 2.5 - i * 0.4))
		var height := 0.49 + 0.09 * cos(_time * 3.2 - i * 0.61)
		_silk(FIN, Vector2(711, 997), at, d * 1.16, 0.62 + height, Color("#e1bfa2"))
		draw_set_transform(at, turn)
		draw_texture_rect_region(Cloth, Rect2(-f * 0.5, -d * 0.5, f, d), DISK)
		draw_set_transform(Vector2.ZERO)
		_silk(FIN, Vector2(711, 997), at + Vector2(0, d * 0.14), d, -0.65 - height)
		draw_circle(at, 3.7, GOLD, true, -1, true)
		if _warm > 0.04:
			Wash.glow(self, at, Vector2.ONE * d * 0.95, Color(1, 0.64, 0.19, _warm * 0.46))
	var pitch := -0.17 + 0.10 * sin(_time * 2.4 + 0.5)
	_silk(HEAD, Vector2(153, 373), _path[0] + Vector2(-49, 5), 174, pitch)
	var knot := _path[3]
	draw_line(knot, knot + Vector2.DOWN * 29, GOLD, 2.6, true)


func _ribbon(root: Vector2, lane: int) -> void:
	var a := root
	for i in range(1, 27):
		var t := i / 26.0
		var w := 8.8 * t - _time * 5 + lane * 0.66
		var b := root + Vector2(-t * (238 + 43 * lane),
				t * (45 + 13 * lane + 24 * sin(w)) + (30 - 18 * _tension) * sin(t * PI))
		var thick := (8 - t * 5) * (0.83 + 0.17 * sin(w))
		draw_line(a, b, LACQUER, thick + 1.6, true)
		draw_line(a, b, Color("#f13f19") if lane else GOLD, thick, true)
		a = b
