extends Node2D

# Register the standing frames on the hooves. In the air, register
# the ribcage so that extending the legs doesn't move the whole deer.
const Sheet := preload("res://assets/generated/animation/copper_stag.png")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const CUTS := [
	Rect2(16, 3, 400, 265), Rect2(417, 4, 322, 275), Rect2(782, 11, 287, 277), Rect2(1127, 21, 305, 268),
	Rect2(32, 338, 299, 297), Rect2(358, 329, 335, 322), Rect2(748, 315, 301, 329), Rect2(1079, 308, 363, 312),
	Rect2(33, 675, 296, 353), Rect2(386, 674, 269, 354), Rect2(735, 670, 287, 358), Rect2(1089, 792, 348, 236)
]
const FEET := [
	Vector2(212, 298), Vector2(571, 271), Vector2(922, 279), Vector2(1274, 281),
	Vector2(171, 626), Vector2(525, 642), Vector2(898, 633), Vector2(1270, 617),
	Vector2(149, 1018), Vector2(507, 1018), Vector2(845, 1018), Vector2(1208, 1018)
]
const HORN := [
	Vector2(57, -255), Vector2(60, -225), Vector2(57, -224), Vector2(70, -218),
	Vector2(63, -214), Vector2(64, -259), Vector2(48, -268), Vector2(56, -260),
	Vector2(81, -292), Vector2(52, -292), Vector2(61, -295), Vector2(176, -166)
]
enum { REST = 8, LISTEN, CALL, GRAZE }
var _hide := Sprite2D.new()
var _index := -1
var _glow := 0.0
var _clock := 0.0


func _ready() -> void:
	_hide.centered = false
	_hide.texture = Sheet
	_hide.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_hide.region_enabled = true
	_hide.region_filter_clip_enabled = true
	_hide.scale = Vector2.ONE * 0.332
	add_child(_hide)
	pose(0, REST, 1, 0)


func pose(dt: float, index: int, way: int, glow: float) -> void:
	scale.x = float(way) * scale.y
	_clock = fposmod(_clock + dt, 32)
	_glow = glow
	if _index != index:
		_index = index
		_hide.region_rect = CUTS[index]
		_hide.offset = CUTS[index].position - FEET[index]
	_hide.scale.y = 0.332 + (sin(_clock * 3.2) * 0.003 if index >= REST else 0.0)
	queue_redraw()


func _draw() -> void:
	var antler: Vector2 = HORN[_index] * _hide.scale
	Wash.glow(self, antler, Vector2(64, 45), Color(1, 0.75, 0.22, 0.29 + _glow * 0.54))
	for i in 7:
		var t := fposmod(_clock * 0.85 + i * 0.29, 1.0)
		var spark := antler + Vector2(23 * sin(5.3 * i + t * 1.7) - t * 16, -49 * t)
		draw_circle(spark, 1.08 + _glow, Color(1, 0.88, 0.58, sin(t * PI)), true, -1, true)
