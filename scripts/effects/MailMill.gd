extends Node2D

# The die sits behind the open part of the cabinet. Its striking face,
# the letters on the anvil and the pulse of light all meet on one frame.
const Art := preload("res://assets/generated/foregrounds/swallow_press.png")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const FRAME := Rect2(19, 0, 690, 680)
const DIE := Rect2(717, 15, 483, 650)
const SLOT := Rect2(39, 684, 578, 570)
const NOTE := Rect2(641, 779, 584, 418)
const GOLD := Color("#ffce61")
var _height := 178.0
var _beat := 0.0
var _time := 0.0
var _loaded := 0.0
var _burst := 3.0
var _exit: Vector2
var _inlet: Vector2
var _loft := 0.0
var _turned := false


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func mount(size: float, left: Vector2, right: Vector2, rise: float) -> void:
	_height = size
	_loft = rise
	_inlet = left
	_exit = right


func strike(back: bool) -> void:
	if back != _turned:
		var other := _exit
		_exit = _inlet
		_inlet = other
		_turned = back
	_burst = 0.0


func turn(dt: float, ready: bool) -> void:
	_time = fposmod(_time + dt, TAU * 60)
	_loaded = move_toward(_loaded, 1 if ready else 0, dt * 4)
	_burst += dt
	_beat = (1 - smoothstep(0.12, 0.58, _burst)) * (1 + 0.08 * sin(_burst * 41))
	queue_redraw()


func _piece(cut: Rect2, foot: Vector2, h: float, tint := Color.WHITE) -> void:
	var w := cut.size.x * h / cut.size.y
	draw_texture_rect_region(Art, Rect2(foot - Vector2(0.5 * w, h), Vector2(w, h)), cut, tint)


func _letter(at: Vector2, angle: float, size: float, glow: float) -> void:
	draw_set_transform(at, angle)
	Wash.glow(self, Vector2.ZERO, Vector2(2.8, 2.2) * size, Color(GOLD, glow))
	_piece(NOTE, Vector2(0, size * 0.5), size)
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	var foot := Vector2.DOWN * 6
	var anvil := foot - Vector2.DOWN * (_height * 0.316)
	for inbox in [_inlet, _exit]:
		_piece(SLOT, inbox + foot, 77)
		Wash.glow(self, inbox + Vector2.UP * 34, Vector2(44, 41), Color(GOLD, 0.28 + _loaded * 0.4))
	var shock := maxf(0, 1 - _burst * 3.9)
	var rest := lerpf(0.20, 0.245, _loaded) + 0.014 * sin(_time * 3)
	var end := anvil + Vector2.UP * (1 - _beat) * rest * _height
	_piece(DIE, end, _height * 0.42)
	_piece(FRAME, foot + Vector2.DOWN * 2.1 * shock * sin(_burst * 45), _height)
	Wash.glow(self, anvil, Vector2(88, 64), Color(GOLD, 0.23 + _loaded * 0.32 + shock * 0.37))
	if _burst > 0.41:
		_letter(anvil + Vector2.UP * (12 + _loaded * 7 + sin(_time * 4) * 2), -0.1, _height * 0.15, 0.66)
	# Loose letters trace the way to the mailboxes on either side of
	# the hollow. A second stream rises through the planks.
	for i in 5:
		var t := fposmod(_time * 0.43 + i * 0.2, 1.0)
		for box: Vector2 in [_inlet, _exit]:
			var at := box.lerp(anvil, t) - Vector2.DOWN * (33 + 74 * sin(PI * t))
			var size := (12 + 3 * cos(7 * t)) * smoothstep(0.0, 0.08, minf(t, 1 - t))
			_letter(at, 0.4 * sin(10 * t), size, 0.26)
	if _burst < 1.92:
		for i in 18:
			var t := maxf(0, (_burst - 0.038 * i) * 0.78)
			if t <= 0 or t >= 1:
				continue
			var a := sin(PI * t)
			var side := (-1 if i % 2 else 1)
			var width := (54 + 17 * (i % 5)) * a
			var at := anvil + Vector2(side * width + 26 * sin(11 * t + i), -(_loft + 48) * t)
			if i % 3 == 0:
				at = anvil.lerp(_exit + Vector2.UP * 35, t) + Vector2.UP * (99 + i) * a
			_letter(at, side * (t * 4.2 + 0.2 * i), (12 + (i % 4) * 4) * sqrt(a), 0.42)
	if _loaded > 0.03:
		for i in 17:
			var a := fposmod(_time * 1.1 + i * 0.28, 1.0)
			var point := Vector2(128 * sin(i * 37.3 + a), -_height * (0.38 + a * 0.87))
			draw_line(point, point + Vector2(-1, 4 + 6 * a), Color(GOLD, _loaded * sin(a * PI)), 1.9, true)
