extends "res://scripts/enemies/AlpinePatrol.gd"

enum Beat { VIGIL, TRACE, FALL, SECOND, EXHAUSTED, VEIL, APPEAR }
# Register the brooch and crown; the cloak hem trails behind the shoulders.
const ANCHORS := [Vector2(220,488), Vector2(211,488), Vector2(214,491),
	Vector2(239,491), Vector2(230,485), Vector2(224,481),
	Vector2(229,491), Vector2(222,488), Vector2(222,488),
	Vector2(225,485), Vector2(208,478), Vector2(225,471),
	Vector2(246,486), Vector2(204,489), Vector2(192,485),
	Vector2(232,478), Vector2(202,479), Vector2(196,477)]
const CAST_TIME := 0.76
const FALL_TIME := 0.16
var state := Beat.VIGIL
var mark := Vector2.INF
var mark_angle := 0.0
var height := 0.0
var second := false
var gate := Vector2.INF
var may_blink := false
const SHIFT := 0.42

func allows_patrol_contact() -> bool:
	return state == Beat.VIGIL

func _retreat() -> void:
	if may_blink and _has_target(183):
		may_blink = false
		_face_rider()
		gate = _blink_site(-face,143,181)
		if gate.is_finite():
			_enter(Beat.VEIL)
			return
	_enter(Beat.VIGIL)

func _on_hit() -> void:
	if state == Beat.VEIL:
		gate = Vector2.INF
		may_blink = false
		_enter(Beat.EXHAUSTED)

func _enter(next: Beat) -> void:
	state = next
	age = 0
	if next == Beat.TRACE: may_blink = false
	if next == Beat.FALL:
		struck = false
		SoundManager.play_enemy_action(self, SoundManager.Action.FROST)
	elif next == Beat.EXHAUSTED:
		mark = Vector2.INF
		gate = Vector2.INF

# The stamp belongs to the surface below the rider at the moment the
# oracle raises her hands. Neither the snow mark nor the cut follows them.
func _remember(again: bool) -> void:
	var ground := _floor_below(rider.global_position, 222)
	if ground.is_empty():
		_enter(Beat.EXHAUSTED)
		return
	mark = ground.position
	mark_angle = Vector2.UP.angle_to(ground.normal)
	var ceiling := PhysicsRayQueryParameters2D.create(mark + Vector2.UP * 8, mark + Vector2.UP * 119, 1)
	var roof := get_world_2d().direct_space_state.intersect_ray(ceiling)
	height = 119.0 if roof.is_empty() else absf(roof.position.y - mark.y)
	_face_rider()
	second = again
	_enter(Beat.SECOND if second else Beat.TRACE)

func _act(dt: float) -> void:
	velocity = Vector2(0, velocity.y + 1100.0 * dt)
	move_and_slide()
	if state not in [Beat.VIGIL, Beat.EXHAUSTED] and not _has_target(424):
		_enter(Beat.EXHAUSTED)
	match state:
		Beat.VIGIL:
			if age >= 0.55 and is_on_floor() and _has_target(279):
				_remember(false)
		Beat.TRACE, Beat.SECOND:
			if age >= (0.58 if second else CAST_TIME):
				_enter(Beat.FALL)
		Beat.FALL:
			var delta := rider.global_position - mark
			if absf(delta.x) <= 37 and delta.y >= -height and delta.y <= 7:
				_hit("暮冠侍 · 叠霜" if second else "暮冠侍 · 落霜")
			if age >= FALL_TIME:
				if second:
					may_blink = true
					_enter(Beat.EXHAUSTED)
				else: _remember(true)
		Beat.EXHAUSTED:
			if age >= 1.15: _retreat()
		Beat.VEIL:
			if age >= SHIFT:
				_land_blink(gate)
				gate = Vector2.INF
				_enter(Beat.APPEAR)
		Beat.APPEAR:
			if age >= 0.31: _enter(Beat.VIGIL)

func register_player_melee_hit(_flow: float) -> void:
	if state == Beat.SECOND:
		_enter(Beat.EXHAUSTED)

func take_posture_damage(_amount: int, _from := Vector2.ZERO) -> void:
	if not _is_dead and state in [Beat.TRACE, Beat.SECOND]:
		_enter(Beat.EXHAUSTED)

func _pose(dt: float) -> void:
	var frame := 0
	var lean := 0.0
	match state:
		Beat.VIGIL: frame = motion.frame_at([0,6,7,7,6,17,1,0],clock,1.60,true)
		Beat.VEIL: frame = motion.frame_at([0,6,12,13,8,14,14],age,SHIFT)
		Beat.APPEAR: frame = motion.frame_at([14,8,15,16,17,6],age,0.31)
		Beat.TRACE: frame = motion.frame_at([6,17,1,12,9,10,2,2,2],age,CAST_TIME)
		Beat.SECOND: frame = motion.frame_at([3,16,9,12,10,2,2],age,0.58)
		Beat.FALL:
			frame = 4 if second else 3
			lean = 0.085
		Beat.EXHAUSTED:
			frame = motion.frame_at([11,15,5,5,5,5,13,7,6,0],age,1.15)
			lean = 0.08 * (1.0 - smoothstep(0.0, 0.79, age))
	_plant(frame, ANCHORS[frame], 0.213, dt, lean, 0.015 * sin(clock * 4))
	sprite.position.y -= 12 + 3 * sin(clock * 2.7)
	sprite.modulate.a = move_toward(sprite.modulate.a, 1.0, 8.0 * dt)
	if state == Beat.VEIL: sprite.modulate.a = 1.0-0.92*smoothstep(0.08,SHIFT,age)
	if state == Beat.APPEAR: sprite.modulate.a = 0.08+0.92*smoothstep(0,0.27,age)
	if state == Beat.EXHAUSTED:
		sprite.position.y += 12 * smoothstep(0.0,0.18,age) * (1.0 - smoothstep(0.5, 1.0, age))
		sprite.self_modulate = Color("#a2c1cf")

func _draw() -> void:
	if _is_dead: return
	if state == Beat.VEIL: _blink_mark(gate,age/SHIFT,Color("#ffdc8d"))
	if not mark.is_finite(): return
	var at := to_local(mark)
	var tint := Color("#ffad8b") if second else Color("#ffdf8a")
	if state in [Beat.TRACE, Beat.SECOND]:
		var t := smoothstep(0.0, 0.58 if second else CAST_TIME, age)
		# Frost grows on the two banks of the marked strip, not over the rider's face.
		var reach := 37.0 / cos(mark_angle)
		draw_set_transform(at, mark_angle, Vector2(1, 0.24))
		_effect(Tell.SEAL, Rect2(-reach,-reach,2*reach,2*reach), Color(tint, 0.78))
		draw_set_transform(at, mark_angle)
		for side in [-1, 1]:
			var size := Vector2(18, lerpf(8.0, 20.0, t))
			_effect(Tell.SHARDS, Rect2(Vector2(side * reach - 9, 2 - size.y), size), tint)
		if height > 96.0:
			var gem := at + Vector2.UP * (height - lerpf(10.0, 19.0, t))
			var r := lerpf(21.0, 15.0, t)
			draw_set_transform(gem, (1.0 - t) * 0.78)
			_effect(Tell.SEAL, Rect2(-Vector2.ONE*r, Vector2.ONE*2*r), tint)
	elif state == Beat.FALL:
		var a := 1.0 - smoothstep(0.094, FALL_TIME, age)
		_effect(Tell.COLUMN, Rect2(at - Vector2(55, height), Vector2(110, height+11)), Color(1,1,1,a))
