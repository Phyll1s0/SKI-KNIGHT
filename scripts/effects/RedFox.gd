extends Sprite2D

const COAT := preload("res://assets/generated/animation/rowan_fox.png")
enum { STAND = 8, SIT, NOSE, SLEEP }
const FRAMES := [
	Rect2(1,46,387,202), Rect2(400,60,356,216), Rect2(775,70,371,215), Rect2(1162,51,364,232),
	Rect2(11,393,363,221), Rect2(386,398,369,210), Rect2(763,389,380,223), Rect2(1147,386,387,203),
	Rect2(13,710,359,275), Rect2(446,683,254,307), Rect2(775,762,370,221), Rect2(1197,778,286,211)
]
# The chest stays level as the legs tuck underneath the belly.
const PAWS := [
	Vector2(227,258), Vector2(582,250), Vector2(983,263), Vector2(1365,256),
	Vector2(215,597), Vector2(610,594), Vector2(971,593), Vector2(1362,599),
	Vector2(221,968), Vector2(578,959), Vector2(986,959), Vector2(1349,958),
]
const SNIFF := [Vector2(126,-130), Vector2(104,-217), Vector2(96,0), Vector2(17,-55)]


func _init() -> void:
	texture = COAT
	centered = false
	region_enabled = true
	region_filter_clip_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pose(Vector2.ZERO, SLEEP, -1)


func pose(at: Vector2, index: int, side: int, angle := 0.0, size := 1.0) -> void:
	position = at
	scale = Vector2(side, 1) * (0.223 * size)
	rotation = angle
	region_rect = FRAMES[index]
	offset = region_rect.position - PAWS[index]


func nose(index: int) -> Vector2:
	return transform * (SNIFF[index - STAND] if index >= STAND else Vector2(139,-117))


# Let a resting fox step clear of the skier's boots while the player
# reads. Its paws follow the grade. The fixed interaction point stays
# at the den or on the original branch.
func sit_near(path: PackedVector2Array, home: Vector2, foot: Vector2, idle: int,
		side: int, shift: float, size: float, clock: float, dt: float) -> void:
	const Snow := preload("res://scripts/patrol/Relief.gd")
	var dx := foot.x - home.x
	var target := home.x + shift
	if absf(dx) < 218 and absf(foot.y - home.y) < 93:
		if absf(dx) < 26:
			side = -1 if position.x > home.x else 1
		else:
			side = -1 if dx < 0 else 1
		target = home.x - side * 77
	var x := move_toward(position.x, target, dt * 570)
	if absf(position.x - home.x) > 270: x = target
	var moving := absf(x - target) > 2
	if moving:
		side = int(signf(target - x))
		idle = int(clock * 21) % 8
	var angle := (Snow.foot(path, x + 14) - Snow.foot(path, x - 14)).angle()
	pose(Snow.foot(path, x), idle, side, angle, size)
