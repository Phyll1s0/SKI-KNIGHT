extends "res://scripts/enemies/AlpinePatrol.gd"

# The five sentinels share stance and recovery, not their attack patterns.
enum Beat { PATROL, TELL, COMMIT, RECOVER }
@export var victory_flag := ""
var side_duel := false
var _long_form := false
@export var recovery_sheet: Texture2D
@export var reach := 310.0
@export var warning := 0.73
@export var active := 0.41
@export var recovery := 1.14
@export var gait := 74.0
var state := Beat.PATROL
var enraged := false
var aim := Vector2.ZERO
var origin := Vector2.ZERO
var chain := 0
var trail := PackedVector2Array()
var foot := Vector2.ZERO
var _walk_dir := -1
var _withdraw_from := -1.0

func _ready() -> void:
	if not victory_flag.is_empty() and GameManager.has_story_flag(victory_flag):
		# queue_free runs at the end of the frame, after pending physics ticks.
		set_physics_process(false)
		hide()
		collision_layer = 0
		queue_free()
		return
	pose_pages.append(recovery_sheet)
	super._ready()
	if not victory_flag.is_empty():
		defeated.connect(_claim,CONNECT_ONE_SHOT)

func _claim() -> void:
	if GameManager.has_story_flag(victory_flag): return
	GameManager.set_story_flag(victory_flag)
	SaveSystem.save()

func _enter(next: Beat) -> void:
	_withdraw_from = age if state == Beat.TELL and next == Beat.RECOVER else -1.0
	state = next
	age = 0
	if next == Beat.TELL:
		_face_rider()
		velocity.x = 0
		aim = rider.global_position
		origin = global_position
		# Side keepers alternate the short and returning forms before they
		# commit to the full pattern below half health.
		enraged = hp * 2 <= max_hp or (side_duel and _long_form)
		if side_duel:
			_long_form = not _long_form
		struck = false
		chain = 0
		var floor_hit := _floor_below(origin, 98)
		if floor_hit.is_empty():
			_enter(Beat.RECOVER)
			return
		foot = floor_hit.position
		trail = _snow_line(foot, face, ceili((reach+44) / 9.0))
		_prepare()
	elif next == Beat.COMMIT:
		SoundManager.play_enemy_action(self,_sound())
	elif next == Beat.RECOVER:
		velocity.x = 0

func _act(dt: float) -> void:
	if state in [Beat.TELL,Beat.COMMIT] and not _has_target(reach + 260):
		_enter(Beat.RECOVER)
	match state:
		Beat.PATROL:
			var speed := 0.0
			if _has_target(reach + 110) and absf(rider.global_position.y-global_position.y) < 105.0:
				_face_rider()
				var gap := absf(rider.global_position.x-global_position.x)
				if is_on_floor() and gap < reach and age >= 0.32:
					_enter(Beat.TELL)
				elif gap > reach * 0.62 and RULES.has_footing_ahead(self, face):
					speed = face * gait
			else:
				var home: Vector2 = get_meta("combat_spawn_position")
				if absf(home.x-global_position.x) > 64:
					_walk_dir = 1 if home.x > global_position.x else -1
				_walk_dir = RULES.patrol_direction(self,_walk_dir,64)
				if is_on_floor() and RULES.has_footing_ahead(self,_walk_dir):
					face = _walk_dir
					speed = face*gait*0.56
			velocity.x = move_toward(velocity.x,speed,800*dt)
		Beat.TELL:
			_windup()
			if state == Beat.TELL and age >= warning: _enter(Beat.COMMIT)
		Beat.COMMIT:
			_strike(dt)
			if age >= active: _enter(Beat.RECOVER)
		Beat.RECOVER:
			if age >= recovery: _enter(Beat.PATROL)
	velocity.y += 1230 * dt
	move_and_slide()
	motion.walk(self, state == Beat.PATROL, 74, dt)

func _prepare() -> void:
	pass

func _windup() -> void:
	pass

func _strike(_dt: float) -> void:
	pass

func _sound() -> SoundManager.Action:
	return SoundManager.Action.HEAVY

# Losing the target during the tell unwinds the preparation. Only an
# actual release can go through the impact and follow-through poses.
func _swing(windup: Array, finish: Array) -> int:
	if state == Beat.RECOVER:
		if _withdraw_from < 0:
			return motion.frame_at(finish,age,recovery)
		var elapsed := _withdraw_from * (1.0 - smoothstep(0,0.36,age))
		return motion.frame_at(windup,elapsed,warning) if elapsed > 0.0 else 0
	return motion.frame_at(windup,age,warning)

func _weight() -> float:
	if state == Beat.RECOVER and _withdraw_from >= 0:
		return 0.08 * smoothstep(0,warning,_withdraw_from) * (1.0 - smoothstep(0,0.36,age))
	match state:
		Beat.TELL: return 0.08 * smoothstep(0,warning,age)
		Beat.COMMIT: return -0.065 * (1-smoothstep(0,0.22,age))
		Beat.RECOVER: return 0.13 * (1-smoothstep(0,0.39,age))
	return 0.022 * sin(clock * 3.7) + 0.032 * sin(motion.stride * TAU)

func _stride_frame() -> int:
	return _stride([6,7,8,9,10,11])

func _stand(frame: int, pivots: Array, size: float, dt: float, tilt := 0.0) -> void:
	if state == Beat.PATROL:
		frame = _stride_frame() if absf(velocity.x) > 2 else _stride([0])
		tilt = 0.022 * sin(motion.stride * TAU)
	elif state == Beat.TELL:
		frame = _gather(frame)
	elif state == Beat.RECOVER:
		tilt = 0.0 if _withdraw_from >= 0 else 0.08 * (1-smoothstep(0.18,recovery,age))
	_plant(frame,pivots[frame],size,dt,tilt,_weight(),0.58)
	if state == Beat.TELL:
		sprite.self_modulate = Color.WHITE.lerp(Color(1.55,1.21,1.05),smoothstep(warning*0.63,warning,age))
	elif state == Beat.RECOVER:
		sprite.self_modulate = Color("#bdcce2").lerp(Color.WHITE,smoothstep(0,recovery,age))

func _danger(point: Vector2, half_size: Vector2, label: String) -> void:
	var gap := (rider.global_position-point).abs()
	if gap.x <= half_size.x and gap.y <= half_size.y:
		_hit(label,RiderImpact.HEAVY)

# Damage and paint sample the same bank; neither continues in midair over a drop.
func _crest(points: PackedVector2Array, distance: float, radius: float, label: String) -> void:
	if distance >= 0 and distance <= (points.size()-1)*9:
		_danger(_on_line(points,distance) + Vector2.UP*16, Vector2(radius,24), label)

func _spray(points: PackedVector2Array, distance: float, radius: float, glow: Color) -> void:
	if distance < 0 or distance > (points.size()-1)*9: return
	draw_set_transform(to_local(_on_line(points,distance)),0,Vector2(-signf(points[-1].x-points[0].x),1))
	_effect(Tell.SPRAY, Rect2(-radius,-42,radius*2,48),glow)

func _warning_at(p: Vector2, radius: float, glow: Color, t: float) -> void:
	draw_set_transform(to_local(p))
	for side in [-1,1]:
		var h := 8.0 + 16.0 * t
		_effect(Tell.SHARDS, Rect2(side*radius-13,-h,26,h+2), glow)
