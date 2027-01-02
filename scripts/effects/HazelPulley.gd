extends Node2D

# The cord, wheel, basket and squirrel share the same hoist travel. The
# porch can sit on either slope. Nothing above the planks is a platform.
const MILL := preload("res://assets/generated/foregrounds/hazel_pulley.png")
const COAT := preload("res://assets/generated/animation/nutcracker_leap.png")
const Cone := preload("res://scripts/effects/AmberCone.gd")
const Light := preload("res://scripts/effects/ReflectedLight.gd")
const HUT := Rect2(15, 2, 723, 601)
const RIM := Rect2(840, 5, 620, 617)
const BOWL := Rect2(9, 677, 749, 308)
const TREAD := Rect2(770, 693, 763, 230)
const FRAMES := [
	Rect2(2, 8, 366, 303), Rect2(373, 12, 396, 304), Rect2(773, 9, 381, 300), Rect2(1154, 12, 378, 300),
	Rect2(0, 347, 364, 296), Rect2(370, 345, 403, 285), Rect2(778, 330, 371, 308), Rect2(1156, 343, 371, 300),
	Rect2(7, 661, 350, 351), Rect2(388, 661, 356, 351), Rect2(790, 661, 340, 351), Rect2(1168, 661, 330, 351),
]
const PAWS := [
	Vector2(231, 276), Vector2(624, 259), Vector2(1007, 280), Vector2(1390, 280),
	Vector2(221, 613), Vector2(592, 565), Vector2(982, 597), Vector2(1394, 616),
	Vector2(231, 988), Vector2(601, 988), Vector2(997, 988), Vector2(1373, 988),
]
const WOOD := Color("#321c25")
const SHINE := Color("#ffe2a4")
const GOLD := Color("#f5aa42")
const AXLE := Vector2(29, -141)
const TRAVEL := 0.57
const HAUL := 1.74
var _animal: Sprite2D
var _wheel: Sprite2D
var _dish: Sprite2D
var _nut := Cone.new()
var _porch := Vector2.ZERO
var _bottom := 0.0
var _side := 1
var _spark := 0.0
var _tug := 0.0
var _clock := 0.0


func mount(direction: int, reach: float, sill: Vector2, angle: float) -> void:
	_side = direction
	_bottom = reach
	_porch = sill + Vector2(-39 * _side, -34)
	var hut := _piece(HUT, Vector2(414, 554), sill, 0.199)
	hut.scale.x *= _side
	_piece(TREAD, Vector2(1148, 791), Vector2(0, -6), 0.22).rotation = angle
	_wheel = _piece(RIM, Vector2(1147, 309), AXLE, 0.106)
	add_child(_nut)
	_dish = _piece(BOWL, Vector2(381, 782), Vector2.ZERO, 0.135)
	_animal = Sprite2D.new()
	_animal.texture = COAT
	_animal.region_filter_clip_enabled = true
	_animal.region_enabled = true
	_animal.centered = false
	_animal.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_animal)


func _piece(region: Rect2, pivot: Vector2, at: Vector2, zoom: float) -> Sprite2D:
	var piece := Sprite2D.new()
	piece.texture = MILL
	piece.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	piece.centered = false
	piece.region_enabled = true
	piece.region_filter_clip_enabled = true
	piece.region_rect = region
	piece.position = at
	piece.offset = region.position - pivot
	piece.scale = Vector2.ONE * zoom
	add_child(piece)
	return piece


func _pose(pos: Vector2, frame: int, right: int) -> void:
	_animal.position = pos
	_animal.region_rect = FRAMES[frame]
	_animal.offset = _animal.region_rect.position - PAWS[frame]
	_animal.scale = Vector2(right, 1) * 0.214


func turn(time: float, age: float, ready: bool) -> void:
	_clock = time
	var lifting := smoothstep(0, TRAVEL, age)
	var returning := smoothstep(0.96, HAUL, age)
	_tug = lifting - returning
	var rise := _tug * (_bottom + 46)
	_wheel.rotation = rise / 29.0
	_dish.position = Vector2(0, _bottom - 19 - rise)
	_spark = sin(time * 5) * 0.12 + 0.73 if ready else 0.0
	_nut.visible = ready or age >= 0
	_nut.modulate.a = 1.0
	_nut.position = _dish.position + Vector2.UP * 18
	var frame := 9 if ready and sin(time * 3.5) > 0 else 8
	if age < 0:
		_pose(_porch, frame, -_side)
	elif age < TRAVEL:
		var f := smoothstep(0.04, TRAVEL, age)
		var paw := _porch.lerp(Vector2(52 * _side, -49), f) + Vector2.UP * sin(PI * f) * 80
		_pose(paw, 4 if f < 0.12 else (5 if f < 0.87 else 7), -_side)
	elif age < 1.14:
		var f := smoothstep(TRAVEL + 0.04, 1.14, age)
		var paw := Vector2(51 * _side, -50).lerp(_porch, f) + Vector2.UP * sin(PI * f) * 70
		_pose(paw, 7 if f < 0.14 or f > 0.82 else 5, _side if f > 0.14 else -_side)
		_nut.position = paw + Vector2((30 if f > 0.14 else -37) * _side, -25)
	else:
		_pose(_porch, 10 if age < 1.41 else 11, -_side)
		_nut.position = _porch + Vector2(-17 * _side, -30)
	_nut.scale = Vector2.ONE * (0.78 - 0.4 * smoothstep(TRAVEL, 1.17, age))
	if age > 1.13:
		_nut.modulate.a = 1.0 - smoothstep(1.13, 1.28, age)
	if age > 1.29:
		_nut.position = _dish.position + Vector2.UP * 18
		_nut.modulate.a = smoothstep(1.38, HAUL, age)
		_nut.scale = Vector2.ONE * 0.78
	queue_redraw()


func _strand(from: Vector2, to: Vector2, width: float, color: Color) -> void:
	draw_line(from, to, WOOD, width + 3.0, true)
	draw_line(from, to, color, width, true)
	draw_line(from, to, Color(SHINE, 0.77), 1.2, true)


func _draw() -> void:
	var tail := _dish.position + Vector2.UP * 41
	Light.glow(self, _porch, Vector2(106, 76), Color(GOLD, 0.17 + _tug * 0.5))
	Light.glow(self, Vector2(0, -2), Vector2(183, 17), Color(WOOD, 0.61))
	Light.glow(self, _dish.position, Vector2(148, 84), Color(GOLD, _spark * 0.31))
	_strand(Vector2(43, -1), Vector2(43, -146), 13, Color("#825339"))
	_strand(Vector2(90, 2), Vector2(43, -94), 7, Color("#a56631"))
	_strand(Vector2(43, -119), AXLE, 10, GOLD)
	_strand(Vector2(0, AXLE.y), tail, 2.6, GOLD)
	for side in [-1, 1]:
		_strand(tail, _dish.position + Vector2(42 * side, -7), 1.7, GOLD)
	draw_circle(tail, 5.6, WOOD, true, -1, true)
	draw_arc(tail, 4.3, 0, TAU, 13, GOLD, 2.4, true)
	if _tug > 0:
		for i in 12:
			var t := fposmod(_clock * 1.43 + i * 0.115, 1)
			var p := _dish.position + Vector2(53 * sin(i * 4.81 + t), 88 * t - 12)
			Light.glow(self, p, Vector2.ONE * 43, Color(GOLD, _tug * sin(PI * t) * 0.81))
			draw_circle(p, 2, Color(SHINE, _tug * sin(PI * t)))
