extends Sprite2D

const COAT := preload("res://assets/generated/animation/star_leopard.png")
enum { WAIT = 8, NOSE, LOOK, SIT }
const FRAMES := [
	Rect2(11, 57, 374, 190), Rect2(405, 50, 370, 230), Rect2(794, 52, 349, 231), Rect2(1177, 52, 350, 230),
	Rect2(7, 374, 362, 226), Rect2(386, 368, 337, 231), Rect2(742, 375, 361, 207), Rect2(1118, 377, 416, 199),
	Rect2(12, 665, 350, 286), Rect2(394, 683, 349, 265), Rect2(778, 672, 374, 279), Rect2(1203, 664, 273, 295)
]
# Stabilise the shoulder through the stride. The pendant moves with the
# original drawing, independently of the chest and the paw contacts.
const FEET := [
	Vector2(213, 265), Vector2(591, 269), Vector2(991, 274), Vector2(1377, 273),
	Vector2(201, 591), Vector2(578, 590), Vector2(930, 592), Vector2(1330, 589),
	Vector2(207, 942), Vector2(580, 939), Vector2(994, 942), Vector2(1339, 944)
]
const STAR := [
	Vector2(317, 171), Vector2(695, 189), Vector2(1071, 205), Vector2(1447, 209),
	Vector2(294, 534), Vector2(649, 507), Vector2(1028, 509), Vector2(1455, 493),
	Vector2(322, 800), Vector2(656, 903), Vector2(1097, 802), Vector2(1438, 789)
]
var _step := WAIT
var _glass := ShaderMaterial.new()


func _init() -> void:
	texture = COAT
	centered = false
	region_enabled = true
	region_filter_clip_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_glass.shader = preload("res://scripts/effects/LensSnow.gdshader")
	material = _glass


func show_at(where: Vector2, step: int, side: int, pitch: float, solid: bool, fade: float, time: float) -> void:
	_step = step
	region_rect = FRAMES[step]
	offset = region_rect.position - FEET[step]
	position = where
	rotation = pitch
	scale = Vector2(side, 1) * (0.434 if solid else 0.372)
	_glass.set_shader_parameter("reflection", not solid)
	_glass.set_shader_parameter("amount", fade)
	_glass.set_shader_parameter("time", time)


func pendant() -> Vector2:
	return transform * (STAR[_step] - FEET[_step])
