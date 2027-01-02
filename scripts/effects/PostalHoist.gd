extends Node2D

# Local origin is the surface of the bridge, directly above the grip.
const ART := preload("res://assets/generated/foregrounds/swallow_hoist.png")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const BEAM := Rect2(10, 134, 607, 360)
const SHEAVE := Rect2(680, 42, 520, 526)
const STRAP := Rect2(12, 633, 596, 566)
const LOAD := Rect2(679, 633, 536, 566)
const AXLE := 43.0
const RADIUS := 14.0
var _other := 0.0
var _hand: Sprite2D
var _weight: Sprite2D
var _pulleys: Array[Sprite2D] = []
var _eye: Vector2
var _spark := 0.0
var _tension := 0.0


func _part(region: Rect2, pivot: Vector2, width: float) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = ART
	sprite.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.region_enabled = true
	sprite.region_filter_clip_enabled = true
	sprite.region_rect = region
	sprite.centered = false
	sprite.offset = region.position - pivot
	sprite.scale = Vector2.ONE * width / region.size.x
	add_child(sprite)
	return sprite


func mount(side: int) -> void:
	_other = 110.0 * side
	_part(BEAM, Vector2(314, 246), 124).position.x = _other * 0.5
	for x: float in [0.0, _other]:
		var pulley := _part(SHEAVE, Vector2(940, 305), 35)
		pulley.position = Vector2(x, AXLE)
		_pulleys.append(pulley)
	_hand = _part(STRAP, Vector2(309, 1138), 52)
	_weight = _part(LOAD, Vector2(944, 682), 39)


func pull(grip: Vector2, tail: float, attention: float, tight: float) -> void:
	_hand.position = grip
	_hand.rotation = -atan2(grip.x, grip.y - AXLE)
	_eye = _hand.position + Vector2.UP.rotated(_hand.rotation) * 39
	_weight.position = Vector2(_other, 62.0 + tail)
	for wheel in _pulleys:
		wheel.rotation = signf(_other) * tail / RADIUS
	_spark = attention
	_tension = tight
	queue_redraw()


func _draw() -> void:
	var line := PackedVector2Array([_eye, Vector2(0, AXLE), Vector2(_other, AXLE), _weight.position])
	draw_polyline(line, Color("#392439"), 4.0, true)
	draw_polyline(line, Color("#f3bc66"), 1.8, true)
	Glow.glow(self, _hand.position, Vector2(67, 40), Color(1, 0.63, 0.17, 0.28 * _spark))
	if _tension > 0.0:
		Glow.glow(self, Vector2(_other * 0.5, AXLE), Vector2(108, 68), Color(1, 0.79, 0.38, _tension * 0.46))
