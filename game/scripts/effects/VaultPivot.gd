extends Sprite2D

# Side to front, then mirror the same weight transfer to face the other way.
# The atlas has a different density and gutter on each foot.
const SOLES := [Vector2(335,373),Vector2(321,375),Vector2(313,378),
	Vector2(323,378),Vector2(305,378),Vector2(302,378)]
const HEIGHTS := [288.0,294.0,297.0,300.0,296.0,296.0]
const STEPS := 10
var _step := 0.0

func _ready() -> void:
	texture = preload("res://assets/generated/animation/vault_pivot.webp")
	hframes = 3
	vframes = 2
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	use_parent_material = true
	hide()

func turn(body: Sprite2D, allow: bool, sole: float, delta: float) -> void:
	var target := float(STEPS if body.flip_h else 0)
	_step = move_toward(_step,target,60.0*delta) if allow else target
	if _step == target:
		if visible:
			hide()
			body.self_modulate.a = 1.0
		return
	body.self_modulate.a = 0.0
	show()
	var key := roundi(_step)
	frame = mini(key,STEPS-key)
	flip_h = key > STEPS/2
	scale = Vector2.ONE * (134.0 / HEIGHTS[frame])
	var pivot: Vector2 = (SOLES[frame] + get_rect().position)*scale
	position = Vector2(pivot.x if flip_h else -pivot.x,body.get_rect().position.y + sole - pivot.y)
