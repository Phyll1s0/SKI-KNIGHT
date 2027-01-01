extends Node2D

# Coordinate on the snow below the harness, including the short
# flight phase of a gallop. Frame widths vary with the stride.
const SHEET := preload("res://assets/generated/animation/alpine_rescue.png")
const CUTS := [
	Rect2(24, 38, 396, 216), Rect2(442, 53, 374, 234), Rect2(853, 53, 375, 219),
	Rect2(26, 346, 367, 231), Rect2(424, 345, 389, 226), Rect2(838, 325, 420, 212),
	Rect2(31, 605, 356, 279), Rect2(441, 600, 320, 284), Rect2(853, 585, 310, 299),
	Rect2(23, 916, 364, 285), Rect2(426, 920, 350, 280), Rect2(866, 906, 362, 296)
]
const ROOTS := [
	Vector2(222, 276), Vector2(625, 274), Vector2(1032, 277),
	Vector2(209, 566), Vector2(623, 557), Vector2(1031, 556),
	Vector2(192, 871), Vector2(601, 871), Vector2(1011, 873),
	Vector2(196, 1189), Vector2(592, 1186), Vector2(1020, 1189)
]
const STRIDE := [5, 0, 1, 2, 3, 4]
const SIZE := 0.222
enum { STAND, SIT, DIG, CALL }

var _coat := Sprite2D.new()
var _step := 0.0
var _pose := -1
var _age := 0.0


func _ready() -> void:
	_coat.texture = SHEET
	_coat.region_enabled = true
	_coat.region_filter_clip_enabled = true
	_coat.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_coat.centered = false
	_coat.scale = Vector2.ONE * SIZE
	add_child(_coat)
	_set_pose(7)


func _set_pose(index: int) -> void:
	if index == _pose:
		return
	_pose = index
	_coat.region_rect = CUTS[index]
	_coat.offset = CUTS[index].position - ROOTS[index]
	queue_redraw()


func move(foot: Vector2, tilt: float, way: int, speed: float, rest: int, dt: float) -> void:
	position = foot
	rotation = tilt
	scale.x = float(way)
	_age += dt
	if speed > 34:
		_step = fposmod(_step + dt * clampf(speed / 131, 1.28, 4.0), 1)
		_set_pose(STRIDE[int(_step * STRIDE.size())])
		return
	match rest:
		STAND:
			_set_pose(6)
		SIT:
			_set_pose(7)
		CALL:
			_set_pose(8 if fposmod(_age, 2.95) < 0.92 else 7)
		DIG:
			_set_pose([9, 11, 10, 9, 10, 11, 6, 6][int(_age * 8) % 8])
			queue_redraw()


func hitch() -> Vector2:
	return to_global(Vector2(-9, -36 if _pose < 6 else -31))


func _draw() -> void:
	var gap := 7.0 if _pose in [0, 2, 5] else 1.3
	draw_set_transform(Vector2.DOWN, 0.0, Vector2(1, 0.14))
	draw_circle(Vector2.ZERO, 36 - gap, Color("#23345a60"), true, -1, true)
	draw_set_transform(Vector2.ZERO)
	if _pose < 9:
		return
	for i in 13:
		var t := fposmod(_age * 2.87 + i * 0.21, 1)
		var p := Vector2(31 - 69 * t, -sin(t * PI) * (8 + 17 * absf(sin(i * 2.41))))
		draw_circle(p, 1.12 + 1.32 * absf(sin(i * 2.8)), Color(0.89, 0.97, 1.0, 1 - t), true, -1, true)
