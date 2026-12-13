extends "res://scripts/enemies/AlpinePatrol.gd"

# A single jump, not a homing tackle. The red knots fall still before take-off.
enum Beat { PACE, KNEEL, BOUND, SKID, RISE }
const SOLES := [Vector2(295,447), Vector2(294,447), Vector2(282,447),
	Vector2(265,420), Vector2(245,451), Vector2(268,450),
	Vector2(291,455),Vector2(257,455),Vector2(265,457),
	Vector2(269,453),Vector2(236,453),Vector2(249,452),
	Vector2(285,454),Vector2(252,455),Vector2(237,455),
	Vector2(273,444),Vector2(255,444),Vector2(237,445)]
const AIR_CENTRES := {16:251, 9:228, 3:235, 4:267, 10:265, 17:274}
const TELL := 0.55
const FLIGHT := 0.62
const GRAVITY := 2280.0
var state := Beat.PACE
var landing := Vector2.ZERO

func allows_patrol_contact() -> bool:
	return state == Beat.PACE

func _enter(next: Beat) -> void:
	state = next
	age = 0

func _prepare() -> void:
	_face_rider()
	var floor_hit := _floor_below(global_position, 54)
	if floor_hit.is_empty(): return
	var trail := _snow_line(floor_hit.position, face, 31)
	var home: Vector2 = get_meta("combat_spawn_position")
	var room := 300.0 - (global_position.x - home.x) * face
	var extent := minf(room, (trail.size() - 1) * 9.0 - 29.0)
	if extent < 52.0: return
	landing = _on_line(trail, clampf(absf(rider.global_position.x-global_position.x), 52.0, extent))
	struck = false
	_enter(Beat.KNEEL)

func _act(dt: float) -> void:
	velocity.y += GRAVITY * dt
	match state:
		Beat.PACE:
			face = RULES.patrol_direction(self, face, 74)
			velocity.x = face * 41.0
			if is_on_floor() and age >= 0.5 and _has_target(254) and absf(rider.global_position.y - global_position.y) < 104:
				_prepare()
		Beat.KNEEL:
			velocity.x = move_toward(velocity.x, 0, dt * 980)
			if not _has_target(420):
				_enter(Beat.RISE)
			elif age >= TELL:
				var dy := landing.y - body.shape.get_rect().end.y - global_position.y
				velocity = Vector2((landing.x - global_position.x) / FLIGHT, dy / FLIGHT - 0.5 * GRAVITY * (FLIGHT - dt))
				SoundManager.play_enemy_action(self,SoundManager.Action.RUSH)
				_enter(Beat.BOUND)
		Beat.SKID, Beat.RISE:
			velocity.x = move_toward(velocity.x, 0, 1210.0 * dt)
			if state == Beat.SKID and age >= 0.72: _enter(Beat.RISE)
			elif state == Beat.RISE and age >= 0.41: _enter(Beat.PACE)
	var falling := velocity.y > 0
	move_and_slide()
	motion.walk(self, state == Beat.PACE, 51.0, dt)
	if state != Beat.BOUND: return
	if falling and age > 0.2:
		var d := rider.global_position-global_position
		if absf(d.x - face * 13) < 47 and absf(d.y) < 40:
			_hit("系铃岩羊 · 踏雪", RiderImpact.HEAVY)
	if is_on_floor() or is_on_wall():
		_enter(Beat.SKID)
		velocity.x = face * 85.0 if RULES.has_footing_ahead(self, face) else 0.0
		SoundManager.play_enemy_action(self, SoundManager.Action.HEAVY)

func take_posture_damage(_amount: int, _source := Vector2.ZERO) -> void:
	if state == Beat.KNEEL: _enter(Beat.SKID)

func _pose(dt: float) -> void:
	var frame := 0
	var pitch := 0.0
	var load := 0.015 * sin(clock * 4)
	match state:
		Beat.PACE:
			frame = _stride([0,12,6,13,7,14,1,15])
			load += 0.031 * sin(motion.stride * TAU * 2)
		Beat.KNEEL:
			frame = _gather(motion.frame_at([1,8,8,2,2,2,16],age,TELL))
			load = 0.10 * smoothstep(0.04, TELL, age)
			pitch = 0.06
		Beat.BOUND:
			frame = motion.frame_at([16,9,9,3,3,4,10,17],age,FLIGHT)
			pitch = clampf(velocity.y * 0.00042, -0.27, 0.20)
		Beat.SKID:
			frame = motion.frame_at([17,11,11,5,5,5,5,5],age,0.72)
			load = 0.14 * (1.0 - smoothstep(0.06, 0.44, age))
		Beat.RISE: frame = motion.frame_at([2,8,6,1],age,0.41)
	var support: Vector2 = SOLES[frame]
	if state == Beat.BOUND:
		# Between takeoff and landing the torso follows the arc, not the hooves.
		var free := smoothstep(0, 0.077, minf(age, FLIGHT - age))
		support.y = lerpf(support.y, AIR_CENTRES[frame] + 184, free)
	_plant(frame, support, 0.224, dt, pitch, load, 0.75)
	if state == Beat.KNEEL:
		sprite.self_modulate = Color.WHITE.lerp(Color(1.38,1.08,0.86), smoothstep(0, TELL, age))

func _draw() -> void:
	if _is_dead: return
	if state in [Beat.KNEEL, Beat.BOUND]:
		var alpha := 0.66 if state == Beat.BOUND else smoothstep(0, 0.28, age)
		draw_set_transform(to_local(landing), 0, Vector2(1,0.26))
		_effect(Tell.SEAL, Rect2(-41,-41,82,82), Color(1.0,0.66,0.39,alpha))
	if state == Beat.SKID and age < 0.34:
		draw_set_transform(Vector2(0,20),Vector2.UP.angle_to(get_floor_normal()), Vector2(-face, 1))
		_effect(Tell.SPRAY, Rect2(-56, -43, 108,52), Color(1,1,1,1.0-age/0.34))
