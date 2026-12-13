extends "res://scripts/enemies/AlpinePatrol.gd"

enum Beat { GLIDE, BRACE, DASH, BRAKE, REVERSE, RECOVER }
const SOLES := [Vector2(228,447),Vector2(242,446),Vector2(260,446),
	Vector2(216,428),Vector2(234,429),Vector2(226,428),
	Vector2(240,453),Vector2(249,456),Vector2(261,455),
	Vector2(234,447),Vector2(237,449),Vector2(231,447),
	Vector2(229,468),Vector2(208,468),Vector2(230,468),
	Vector2(230,442),Vector2(244,439),Vector2(217,442)]
const BRACE_TIME := 0.50
const BRAKE_TIME := 0.47
const LEASH := 262.0
var state := Beat.GLIDE
var second := false
var runout := 0.0
var origin_x := 0.0

func allows_patrol_contact() -> bool:
	return state in [Beat.GLIDE, Beat.BRACE]

func _enter(next: Beat) -> void:
	state = next
	age = 0.0
	match state:
		Beat.BRACE:
			_face_rider()
			second = false
		Beat.DASH:
			struck = false
			origin_x = global_position.x
			var gap := (rider.global_position.x - origin_x) * face
			runout = clampf(gap + 49.0, 106.0, 234.0) if not second else clampf(gap + 17.0, 88.0, 161.0)
			SoundManager.play_enemy_action(self, SoundManager.Action.RUSH)
		Beat.REVERSE:
			second = true
			face *= -1

func _can_run() -> bool:
	var home: Vector2 = get_meta("combat_spawn_position")
	return (global_position.x - home.x) * face < LEASH \
		and not (is_on_wall() and get_wall_normal().x * face < -0.1) and RULES.has_footing_ahead(self, face)

func _act(dt: float) -> void:
	var speed := 0.0
	if state not in [Beat.GLIDE, Beat.RECOVER] and not _has_target(375):
		_enter(Beat.RECOVER)
	match state:
		Beat.GLIDE:
			face = RULES.patrol_direction(self, face, 66.0)
			speed = face * 45.0
			if age >= 0.44 and is_on_floor() and absf(rider.global_position.y-global_position.y) < 78 and _has_target(229):
				_enter(Beat.BRACE)
				speed = 0.0
		Beat.BRACE:
			if age >= BRACE_TIME: _enter(Beat.DASH)
		Beat.DASH:
			if _can_run() and absf(global_position.x - origin_x) < runout and age < 0.61:
				speed = face * (472.0 if second else 534.0)
			else:
				_enter(Beat.BRAKE)
		Beat.BRAKE:
			if age >= BRAKE_TIME:
				var behind := (rider.global_position.x - global_position.x) * face < -11.0
				if behind and not second and absf(rider.global_position.x-global_position.x) <= 216.0 and _has_target(LEASH):
					_enter(Beat.REVERSE)
				else:
					_enter(Beat.RECOVER)
		Beat.REVERSE:
			if age >= 0.21: _enter(Beat.DASH)
		Beat.RECOVER:
			if age >= 0.94: _enter(Beat.GLIDE)

	# A runner must brake before the lip, not several ski lengths beyond it.
	if speed == 0 and not RULES.has_footing_ahead(self, face):
		velocity.x = 0.0
	else:
		velocity.x = move_toward(velocity.x, speed, (4000.0 if state == Beat.DASH else 5500.0) * dt)
	velocity.y += 1090.0 * dt
	move_and_slide()
	motion.walk(self,state==Beat.GLIDE,54,dt)
	if state == Beat.DASH and absf(velocity.x) > 85.0:
		var gap := rider.global_position - global_position
		if gap.x * face >= -11 and gap.x * face <= 41 and absf(gap.y) < 38:
			_hit("折风斥候 · 回锋" if second else "折风斥候 · 疾滑")

func _on_hit() -> void:
	# The brake is the opportunity to stop a second pass.
	if state == Beat.BRAKE:
		_enter(Beat.RECOVER)

func take_posture_damage(_amount: int, _from := Vector2.ZERO) -> void:
	if not _is_dead and state != Beat.RECOVER:
		_enter(Beat.RECOVER)

func _pose(dt: float) -> void:
	var frame := 0
	var weight := sin(clock * 4.3) * 0.021
	var lean := 0.0
	match state:
		Beat.GLIDE:
			frame = _stride([8,14,12,15,13,6,1,7])
			weight += 0.039*sin(motion.stride*TAU)
			lean = 0.03*sin(motion.stride*TAU-0.5)
		Beat.BRACE, Beat.REVERSE:
			var t := smoothstep(0.0, BRACE_TIME if state == Beat.BRACE else 0.21, age)
			frame = motion.frame_at([1,7,16,2,2,9],t,1)
			if state == Beat.BRACE: frame = _gather(frame)
			weight = 0.11 * t
			lean = 0.075*t
		Beat.DASH:
			frame = motion.frame_at([9,15,3,13,3],age,0.34)
			lean = 0.09
		Beat.BRAKE:
			frame = motion.frame_at([10,17,4,4,17,11,16],age,BRAKE_TIME)
			lean = -0.12 * (1.0 - smoothstep(0, 0.36, age))
		Beat.RECOVER:
			frame = motion.frame_at([5,5,5,5,11,16,2,7,14,1,8],age,0.94)
			weight = 0.075 * (1.0 - smoothstep(0, 0.54, age))
	_plant(frame, SOLES[frame], 0.183, dt, lean, weight)
	if frame == 2: sprite.self_modulate = Color(1.35, 1.09, 0.99)

func _draw() -> void:
	if _is_dead or not is_on_floor(): return
	var brake := state == Beat.BRAKE and age < 0.32
	if not brake and state != Beat.DASH: return
	var direction := face if brake else -face
	var t := smoothstep(0, 0.32, age)
	var size := Vector2(62,34) * (1 + t) if brake else Vector2(64,28)
	draw_set_transform(Vector2(0,24), Vector2.UP.angle_to(get_floor_normal()), Vector2(-direction, 1))
	_effect(Tell.SPRAY, Rect2(Vector2(8-size.x, 6-size.y), size), Color(1,1,1,0.98*(1.0-t) if brake else 0.66))
