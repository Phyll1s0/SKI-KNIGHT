extends Node2D

# Silk cords at the two heights share one cleat. Leave the locket on
# the post when the carp flies on to the second pair of lamps.
const Carp := preload("res://scripts/effects/CarpLamp.gd")
const Lamp := preload("res://scripts/effects/DoorLight.gd")
const Glass := preload("res://scripts/effects/BeaconGlass.gd")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const Stars := preload("res://scripts/effects/StarChart.gd")

const PENNANT := 115.0
const CORD := 247.0
var _fish := Carp.new()
var _tags: Array[Sprite2D] = []
var _plaque: Node2D
var _id := 0
var _head := Vector2.ZERO
var _length := 0.0
var _time := 0.0
var _bright := 0.0
var _up := 0.0
var _greet := 0.0
var _lit := false
var _base := Vector2.ZERO
var _lock := Vector2.ZERO
var _pins := PackedVector2Array()


func tie(roots: PackedVector2Array, number: int, flame: bool, far: bool) -> void:
	_id = number
	_lit = flame
	_time = 0.65 * number
	position = roots[0]
	_base = Vector2(0, 5)
	_lock = Vector2(0, -54)
	_length = 521 + 63 * number
	var high := roots[-1] - position
	_head = high + Vector2(20, -233)
	_up = 1.0 if far else 0.0
	_bright = float(flame)
	Lamp.piece(self, Lamp.MAST, _base, 104)
	for pt in roots:
		var center := pt - position + Vector2(-28, -53)
		_pins.append(center)
		var pin := Glass.medal(self, center + Vector2.UP * 26, 79)
		_tags.append(pin)
	_plaque = Lamp.signboard(self, _head + Vector2(-3, 53), number, 27)
	_plaque.modulate = Color.WHITE if flame else Color("#9aabc5")
	add_child(_fish)
	_fish.cut(number, _length)


func loose() -> void:
	_greet = 1
	if _up == 0:
		_up = 0.01


func pose(dt: float, near: float) -> void:
	_time = fposmod(_time + dt, TAU * 20)
	_bright = move_toward(_bright, maxf(near, float(_lit)), dt * 3.8)
	_greet = maxf(0.0, _greet - dt * 1.4)
	if _up > 0:
		_up = minf(1.0, _up + dt * 0.53)
	_plaque.position = _head.lerp(_pins[-1] + Vector2(29, -103), smoothstep(0, 0.34, _up)) + Vector2.DOWN * 53
	var blow := sin(_time * 1.5)
	var end := _head + Vector2(26 * blow, 13 * sin(_time * 2.6))
	var t := _up
	_fish.visible = t < 1
	if _fish.visible:
		_fish.position = end + Vector2(1580 * pow(t, 1.32), -290 * t - 102 * sin(PI * t))
		_fish.rotation = 0.055 * blow - 0.38 * sin(PI * t)
		_fish.modulate.a = 1.0 - smoothstep(0.74, 1.0, t)
		_fish.swim(dt, _bright, _greet)
	for tag in _tags:
		tag.rotation = 0.11 * sin(3.0 * _time) + _greet * sin(_greet * TAU) * 0.77
		tag.modulate = Color("#92c2d6") if t > 0 and _greet <= 0.0 else Color.WHITE
	queue_redraw()


func _sash(pin: Vector2) -> void:
	# The red ribbon is a second place the blade can catch. A lit
	# lantern also draws a curve of bright thread for an early jump.
	var top := PackedVector2Array()
	var tail := PackedVector2Array()
	for j in 19:
		var u := float(j) / 18.0
		var p := pin + Vector2(PENNANT * u, u * (11.0 * sin(_time * 4 - u * 8) - 16))
		top.append(p + Vector2.UP * (7.5 - u * 4.0))
		tail.append(p + Vector2.DOWN * (7.5 - u * 4.0))
	tail.reverse()
	draw_colored_polygon(top + tail, Color("#b73427"))
	draw_polyline(top, Lamp.GILT, 1.68, true)
	draw_polyline(tail, Lamp.INK, 1.8, true)
	if not _lit:
		return
	var cord := PackedVector2Array()
	for j in 21:
		var u := float(j) / 20
		var knot := pin - Vector2(CORD * u, 78 * sin(u * PI * 0.64) + 5 * sin(u * 6 + _time * 4) * u)
		cord.append(knot)
		if j > 0 and j % 5 == 0:
			Stars.star(self, knot, 7.0 + 2 * sin(_time * 4 + j), Lamp.GILT, _time)
	draw_polyline(cord, Color(Lamp.INK, 0.6), 3.7, true)
	draw_polyline(cord, Lamp.GILT, 1.8, true)


func _draw() -> void:
	var hang := _plaque.position
	var hue: Color = Carp.HUES[_id]
	if _up == 0:
		draw_line(hang, _fish.position, Lamp.GILT, 1.9, true)
		Glow.glow(self, _fish.position, Vector2(75, 47), Color(hue, _bright * 0.35))
	draw_line(_lock, hang, Lamp.INK, 7.6, true)
	draw_line(_lock, hang, Color("#935632"), 5.3, true)
	draw_line(_lock + Vector2.RIGHT, hang + Vector2.RIGHT, Lamp.GILT, 1.6, true)
	for pin in _pins:
		_sash(pin)
		var loop := pin + Vector2.UP * 23
		var tie := _lock.lerp(hang, minf(1.0, (loop.y - _lock.y) / (hang.y - _lock.y)))
		draw_line(tie, loop, Lamp.INK, 4.0, true)
		draw_line(tie, loop, Lamp.GILT, 1.55, true)
		if _up == 0 or _greet > 0.0 or _bright > 0.0:
			var glow := _greet + 0.44 + _bright * 0.24
			Glow.glow(self, pin, Vector2(64, 78), Color(hue, glow))
			for j in 9:
				var a := _time * 0.72 + j * TAU / 9
				var radius := 38.0 + sin(a * 3) * 6.0 + (1.0 - _greet) * 103.0 if _greet > 0 else 36.0
				var p := pin + Vector2.from_angle(a) * radius
				Stars.star(self, p, 3.7 * glow, Lamp.GILT, a)
