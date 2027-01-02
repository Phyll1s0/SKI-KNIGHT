extends Node2D

# The two lines share the grip pose with the silk swings. The brass eyes
# travel with the spar, including while the cloth fills and banks.
const SHEET := preload("res://assets/generated/foregrounds/spillway_wings.png")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const RED := Color("#ff9560")
var _spar: Sprite2D
var _reel: Sprite2D
var _wind := 0.0
var _bank := 0.0
var _angle := 0.0
var _light := 0.0
var _phase := 0.0
var _hand := Vector2.ZERO
var _forward := 1.0


func _cut(rect: Rect2, pin: Vector2, ratio: float) -> Sprite2D:
	var piece := Sprite2D.new()
	piece.texture = SHEET
	piece.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	piece.centered = false
	piece.region_enabled = true
	piece.region_filter_clip_enabled = true
	piece.region_rect = rect
	piece.offset = rect.position - pin
	piece.scale = Vector2.ONE * ratio
	add_child(piece)
	return piece


func rig(at: Vector2, tilt: float, small: bool) -> void:
	_reel = _cut(Rect2(371,488,762,500), Vector2(752,955), 0.165 if small else 0.206)
	_reel.position = at
	_reel.rotation = tilt
	_reel.z_index = -2
	hoist()


func hoist() -> void:
	_spar = _cut(Rect2(6,65,1524,310), Vector2(768,340), 0.105)
	_spar.hide()


func fold() -> void:
	_wind = 0.0
	_bank = 0.0
	_angle = 0.0
	_spar.hide()
	queue_redraw()


func trim(dt: float, hand: Vector2, speed: Vector2, lit: bool, facing: int) -> void:
	_phase = fposmod(_phase + dt, 4.0)
	_light = move_toward(_light, 1.0 if lit else 0.0, dt * 7.0)
	if _reel:
		_reel.modulate = Color.WHITE.lerp(Color(1.24,1.14,1.02), _light)
	if hand.is_finite():
		_hand = hand
		_forward = signf(facing)
		_wind = move_toward(_wind, 1.0, dt * 5.7)
		var tension := smoothstep(0.0, 1.0, _wind)
		_bank += (clampf(speed.x * 0.00035, -0.29, 0.29) - _angle) * 127.0 * dt
		_bank -= _bank * dt * 13.0
		_angle += _bank * dt
		_spar.visible = true
		_spar.scale = Vector2(0.3 + 0.7 * tension, 0.48 + 0.52 * tension) * 0.105
		_spar.position = hand + Vector2.RIGHT * (_forward * 11.0) + Vector2.UP.rotated(_angle) * (31.0 + 46.0 * tension)
		_spar.rotation = _angle + sin(_phase * TAU * 2) * 0.019
	elif _spar.visible:
		fold()
	queue_redraw()


# The loose end runs out of the same brass eye as the wound canvas.
# It stands up under tension, then drops when the skier takes the sail.
func _streamer() -> void:
	var eye := _reel.transform * Vector2(90,-425)
	var strand := PackedVector2Array()
	var line := PackedVector2Array()
	var thread := PackedVector2Array()
	var reach := 47.0 + 22.0 * _light
	var pull := 0.56 + 0.32 * _light + 0.07 * cos(_phase * TAU)
	var axis := Vector2(1.0 - 0.48 * _light, -pull)
	var normal := Vector2(-axis.y,axis.x).normalized()
	for j in 17:
		var t := j / 16.0
		var crest := sin(t * 7.2 - _phase * TAU * 1.5)
		var at := eye + axis * t * reach + normal * (crest * t * 10.0 - sin(t * PI) * 12.0)
		var edge := normal * (4.0 - t * t * 3.8)
		strand.append(at - edge)
		line.append(at + edge)
		thread.append(at - edge * 0.61)
	line.reverse()
	strand.append_array(line)
	draw_colored_polygon(strand, Color("#a92630"))
	draw_polyline(thread, Color("#ffbd6b"), 1.0, true)


func _draw() -> void:
	if _reel:
		var hub := _reel.transform * Vector2(-38,-216)
		if _light > 0.01:
			Glow.glow(self, hub, Vector2(108,89), Color(RED, 0.32 * _light))
		_streamer()
	if not _spar.visible:
		return
	var bar := Vector2.RIGHT.rotated(_angle * 0.5)
	var dark := Color("#402c35")
	for side: float in [-1.0,1.0]:
		var eye := _spar.transform * Vector2(-398 if side < 0 else 389, 1)
		var grip := _hand + bar * (side * 8.0 + 6.0 * _forward)
		draw_line(grip, eye, dark, 2.7, true)
		draw_line(grip, eye, Color("#ffe4a6"), 1.15, true)
	var center := _hand + bar * 6.0 * _forward
	draw_line(center - bar * 10, center + bar * 10, dark, 4.5, true)
	draw_line(center - bar * 9, center + bar * 9, Color("#f4bc6a"), 2.1, true)
