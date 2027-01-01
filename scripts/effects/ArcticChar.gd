extends Node2D

const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const BELLY := Color("#fff1c4")
const FIN := Color("#e45e31")
const BACK := Color("#28526a")
const SPOTS := Color("#ffc161")
const EDGE := Color("#153448")
const GIRTH := [1.9, 7.0, 10.0, 11.0, 10.8, 9.0, 6.1, 4.5, 2.8]
var golden := false
var _beat := 0.0
var _depth := 0.0


func swim(at: Vector2, side: int, beat: float, slope: float, depth: float) -> void:
	position = at
	rotation = clampf(slope, -1.25, 1.25) * side
	scale.x = scale.y * side
	_beat = beat
	_depth = depth
	queue_redraw()


func _fin(root: Vector2, tip: Vector2, heel: Vector2, shade: Color) -> void:
	var strip := PackedVector2Array([root, tip, heel])
	if absf((tip - root).cross(heel - root)) < 0.08:
		return
	draw_polygon(strip, PackedColorArray([shade, BELLY, FIN]))
	draw_line(tip, heel, shade, 1.4, true)
	for ray in [0.3, 0.7]:
		draw_line(root, tip.lerp(heel, ray), Color(FIN, 0.7), 0.9, true)


func _draw() -> void:
	var back := Color("#ba452c") if golden else BACK
	var flank := Color("#ffb23c") if golden else Color("#61d2e3")
	var spine := PackedVector2Array()
	for i in GIRTH.size():
		var t := float(i) / 8.0
		spine.append(Vector2(32 - i * 8.0, 10 * sin(_beat - t * 3.4) * t * t))
	var fork := spine[-1]
	var sway := cos(_beat) * 7.0
	if golden:
		Wash.glow(self, Vector2.ZERO, Vector2(71, 43), Color(1, 0.67, 0.21, 0.43))
	for side in [-1, 1]:
		_fin(fork + Vector2(2, side * 2), fork + Vector2(-21, side * 13 + sway),
				fork + Vector2(-11, sway), back)
	_fin(spine[3] + Vector2(1, -8), spine[5] + Vector2(0,-21), spine[5] + Vector2(-3,-5), back)
	_fin(spine[5] + Vector2(0, 5), spine[6] + Vector2(-3,18), spine[6], FIN)
	for i in 8:
		var a := spine[i]
		var b := spine[i + 1]
		var x := Vector2.UP * float(GIRTH[i])
		var y := Vector2.UP * float(GIRTH[i + 1])
		draw_polygon(PackedVector2Array([a,b,b+y,a+x]), PackedColorArray([flank,flank,back,back]))
		draw_polygon(PackedVector2Array([a,b,b-y,a-x]), PackedColorArray([flank,flank,BELLY,BELLY]))
		draw_line(a + x, b + y, EDGE, 1.2, true)
		draw_line(a - x, b - y, BELLY, 1.0, true)
		if i > 1:
			draw_circle(a + x * (0.51 if i % 2 else 0.35), 1.34, SPOTS, true, -1, true)
			draw_circle(a + x * 0.67 + Vector2(-3,0), 0.97, BELLY, true, -1, true)
	_fin(spine[2] + Vector2(-3, 1), spine[4] + Vector2(0, 9 + sway * 0.28), spine[3], FIN)
	draw_arc(Vector2(22, 0), 8, 2.18, 4.23, 14, Color(EDGE, 0.81), 1.2, true)
	draw_circle(Vector2(22,-2.5), 3.3, BELLY, true, -1.0, true)
	draw_circle(Vector2(22.7,-2.5), 2, EDGE, true, -1.0, true)
	draw_line(Vector2(25,1.3), Vector2(32,1.8), EDGE, 1.1, true)
	if _depth > 0:
		Wash.glow(self, Vector2.ZERO, Vector2(74, 44), Color(0.09, 0.59, 0.79, _depth * 0.39))
