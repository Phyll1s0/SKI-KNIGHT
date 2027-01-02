extends "res://scripts/enemies/AlpinePatrol.gd"

enum Beat { WADDLE, CURL, ROLL, UNFURL }
var state := Beat.WADDLE
var turn := 0.0
var start_x := 0.0
# Some short pitches border a landing on one side and a door on the
# other. A second charge cannot start outside that pitch and drift away.
@export var roll_radius := 0.0
const SOLES := [Vector2(254,430),Vector2(246,432),Vector2(250,431),
	Vector2(258,421),Vector2(266,426),Vector2(242,427),
	Vector2(255,432),Vector2(258,434),Vector2(255,428),
	Vector2(256,426),Vector2(242,435),Vector2(249,424),
	Vector2(262,430),Vector2(249,422),Vector2(256,433),
	Vector2(254,417),Vector2(245,421),Vector2(254,424)]

func _enter(next: Beat) -> void:
	state = next
	age = 0.0
	if state == Beat.ROLL:
		start_x = global_position.x
		turn = 0.0
		struck = false
		SoundManager.play_enemy_action(self,SoundManager.Action.RUSH)

func _room_to_roll(direction: float) -> float:
	if roll_radius <= 0.0:
		return INF
	var home: Vector2 = get_meta("combat_spawn_position", global_position)
	return roll_radius - (global_position.x - home.x) * direction


func _act(dt: float) -> void:
	var speed := 0.0
	match state:
		Beat.WADDLE:
			face = RULES.patrol_direction(self,face,64)
			speed = face * 39.0
			if age >= 0.42 and is_on_floor() and _has_target(248) and absf(rider.global_position.y-global_position.y)<84 \
					and _room_to_roll(signf(rider.global_position.x - global_position.x)) > 79:
				_face_rider()
				_enter(Beat.CURL)
		Beat.CURL:
			if not _has_target(347): _enter(Beat.UNFURL)
			elif age >= 0.63: _enter(Beat.ROLL)
		Beat.ROLL:
			if age >= 0.89 or is_on_wall() or absf(global_position.x-start_x)>237 \
					or _room_to_roll(face) <= absf(velocity.x) * dt or not RULES.has_footing_ahead(self,face):
				velocity.x = 0.0
				_enter(Beat.UNFURL)
			else:
				speed = face * 345.0 + 160.0 * get_floor_normal().x
		Beat.UNFURL:
			if age > 1.13: _enter(Beat.WADDLE)
	velocity.x = move_toward(velocity.x,speed,1150.0*dt)
	velocity.y += 1200.0 * dt
	move_and_slide()
	motion.walk(self,state==Beat.WADDLE,38.0,dt)
	if state == Beat.ROLL:
		turn += get_position_delta().x / 21.5
		var d := rider.global_position-global_position
		if absf(d.x)<36 and absf(d.y)<35: _hit("松塔兽 · 卷雪")

func _on_hit() -> void:
	if state == Beat.CURL: _enter(Beat.UNFURL)

func take_posture_damage(_amount: int, _from := Vector2.ZERO) -> bool:
	if state == Beat.ROLL:
		_enter(Beat.UNFURL)
		return true
	return false

func _pose(dt: float) -> void:
	if state == Beat.ROLL:
		_paint(3, 262)
		sprite.offset.y = 5
		sprite.rotation = turn
		sprite.skew = 0.0
		sprite.scale = Vector2.ONE * 0.128
		sprite.position = Vector2(0,-1)
		return
	var frame := _stride([0,12,6,13,14,7,15,1]) if state == Beat.WADDLE else 0
	var weight := 0.04 * sin(motion.stride * TAU)
	var lean := 0.0
	if state == Beat.CURL:
		frame = _gather(motion.frame_at([0,14,8,2,2,16,9,9],age,0.63))
		weight = 0.17 * smoothstep(0,0.52,age)
		lean = 0.2 * smoothstep(0,0.6,age)
	elif state == Beat.UNFURL:
		frame = motion.frame_at([10,4,16,9,17,5,5,5,11,8,14,0],age,1.13)
		weight = 0.14 * sin(age*14.0) * exp(-age*5.0)
		lean = -0.36 * (1.0-smoothstep(0.01,0.28,age))
	_plant(frame,SOLES[frame],0.128,dt,lean,weight)
