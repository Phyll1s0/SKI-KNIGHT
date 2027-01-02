extends Node2D

const SHEET := preload("res://assets/generated/foregrounds/abbey_trapeze.png")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
var _strap: Sprite2D
var _grip: Sprite2D
var _tint: Color
var _gleam := 0.0
var _wake := PackedVector2Array()


func _part(cut: Rect2, axis: Vector2, size: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = SHEET
	s.centered = false
	s.region_enabled = true
	s.region_filter_clip_enabled = true
	s.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.region_rect = cut
	s.offset = cut.position - axis
	s.scale = Vector2.ONE * size
	add_child(s)
	return s


func weave(blue: bool) -> void:
	_tint = Color("#90f7ff") if blue else Color("#ffe086")
	var cut := Rect2(1254,58,119,912) if blue else Rect2(912,58,112,912)
	_strap = _part(cut, cut.position + Vector2.RIGHT * cut.size.x * 0.5, 0.134)
	_part(Rect2(20,76,856,351), Vector2(465,323), 0.168)
	_grip = _part(Rect2(199,678,540,222), Vector2(432,770), 0.124)


func follow(hand: Vector2, light: float, held: bool) -> void:
	_gleam = light
	_strap.rotation = -atan2(hand.x, hand.y)
	_strap.scale.y = maxf(2.0, hand.length() - 5.0) / _strap.region_rect.size.y
	_grip.position = hand
	_grip.rotation = 0.25 * _strap.rotation
	_grip.modulate = Color(1.0, 1.0, 1.0).lerp(Color(1.35, 1.29, 1.04), light)
	if held:
		_wake.append(hand)
	if (not held and not _wake.is_empty()) or _wake.size() > 11:
		_wake.remove_at(0)
	queue_redraw()


func _draw() -> void:
	for i in range(1, _wake.size()):
		draw_line(_wake[i - 1], _wake[i], Color(_tint, i * 0.062), 1.0 + i * 0.6, true)
	if _gleam > 0.0:
		Glow.glow(self, _grip.position, Vector2(71,51), Color(_tint, 0.92 * _gleam))
		Glow.glow(self, Vector2.ZERO, Vector2(62,50), Color(_tint, 0.75 * _gleam))
