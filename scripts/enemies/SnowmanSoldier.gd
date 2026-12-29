extends CharacterBody2D

signal defeated

const _STAGE_SCALING := preload("res://scripts/systems/EnemyStageScaling.gd")
const _ATTACK_TELEGRAPH := preload("res://scripts/systems/BossAttackTelegraph.gd")
const STEP_SHEET := preload("res://assets/generated/animation/patrol_sentry_march.webp")
const STEP_SIZE := 0.166
const STEP_FEET := [Vector2(215,378),Vector2(216,378),Vector2(216,377),Vector2(219,378),
	Vector2(217,379),Vector2(215,379),Vector2(213,378),Vector2(218,379)]
const REACTIONS := preload("res://assets/generated/animation/patrol_sentry_struck.tres")
# The pivot moves from the planted boot to the hip as the sentry falls.
const SUPPORT := [Vector2(216,378), Vector2(241,377), Vector2(215,378), Vector2(234,378),
	Vector2(243,371), Vector2(238,356), Vector2(222,366), Vector2(252,368)]
const FLINCH := [1,1,2,2,3,3]
const BLOCK := [0,0,2,0,0,3]
const BREAK := [1,1,5,6,6,6,6,2,2,0,3,3]
const FALL := [4,5,6,7,7]
const _GENERATED_SHEET_PATH := "res://assets/generated/animation/patrol_sentry_motion.webp"
const _COMBAT_RULES := preload("res://scripts/systems/EnemyCombatRules.gd")
const _ANIMATION_TIMELINE := preload("res://scripts/systems/EnemyAnimationTimeline.gd")

# ── Stats ──────────────────────────────────────────────────
@export var max_hp: int = 70
@export var attack_damage: int = 12
@export var move_speed: float = 85.0
@export var chase_speed: float = 135.0
@export var gravity: float = 980.0
@export var patrol_range: float = 130.0   # pixels from spawn
@export var detect_range: float = 240.0   # aggro radius
@export var attack_range: float = 58.0    # melee reach
@export var attack_cooldown: float = 1.05
@export var slash_windup: float = 0.28
@export var slash_active: float = 0.12
@export var slash_recovery: float = 0.42
@export var allow_slide_step: bool = true
@export var slide_windup: float = 0.20
@export var slide_duration: float = 0.24
@export var slide_recovery: float = 0.36
@export var slide_speed: float = 220.0
@export var exp_reward: int = 30
@export var gold_min: int = 1
@export var gold_max: int = 2

var hp: int = max_hp
var _patrol_dir: int = 1
var _attack_timer: float = 0.0
var _attack_action_timer: float = 0.0
var _attack_hit_done: bool = false
var _hurt_timer: float = 0.0
var _hurt_duration := 0.18
var _reaction := FLINCH
var _facing_dir: float = 1.0

var _is_dead: bool = false
var _chase_elapsed := 0.0
var _slide_cooldown := 0.8
var _slide_dir := 1.0
var _entry_frame := 0
var _slide_entry_speed := 0.0
const HIT_START := 0.42
const BRACE_TIME := 0.41

# State machine
enum State {
	PATROL, CHASE,
	ATTACK_WINDUP, ATTACK_ACTIVE, ATTACK_RECOVERY,
	SLIDE_WINDUP, SLIDE_MOVE, SLIDE_RECOVERY,
	OBSERVE, HURT, DEAD, BRACE
}
var state: State = State.PATROL

@onready var sprite: Sprite2D = $Sprite2D
@onready var attack_area: Area2D = $AttackArea
@onready var detect_area: Area2D = $DetectArea

var _player: CharacterBody2D = null
var _telegraph: BossAttackTelegraph = null

const WALK := [0,4,5,1,5,4]
const _SWING := preload("res://assets/generated/animation/guard_weight_transfer.tres")

var _stance := _ANIMATION_TIMELINE.new()

func _ready() -> void:
	floor_snap_length = 5.0
	_apply_stage_scaling()
	add_to_group("enemy")
	_apply_generated_sprite_sheet()
	_set_facing(1.0)
	attack_area.monitoring = false
	# 敌人体在 layer 3，玩家可穿透；Area2D 改为检测 layer 2（玩家）
	set_collision_layer_value(1, false)
	set_collision_layer_value(3, true)
	attack_area.set_collision_mask_value(1, false)
	attack_area.set_collision_mask_value(2, true)
	detect_area.set_collision_mask_value(1, false)
	detect_area.set_collision_mask_value(2, true)
	_telegraph = _ATTACK_TELEGRAPH.new()
	_telegraph.boss_audio = false
	add_child(_telegraph)
	_COMBAT_RULES.register_spawn(self)
	var ancestor: Node = self
	while ancestor != null:
		if ancestor.scene_file_path.ends_with("/TestMap.tscn"):
			allow_slide_step = false
			# The first guard teaches the keeper's wind-up with a shorter cue.
			_telegraph.boss_audio = true
			_telegraph.warning_pitch = 1.55
			break
		ancestor = ancestor.get_parent()

func _apply_stage_scaling() -> void:
	_STAGE_SCALING.apply(self, [&"attack_damage"])
	hp = max_hp

func _apply_generated_sprite_sheet() -> void:
	if sprite == null:
		return
	var texture := load(_GENERATED_SHEET_PATH) as Texture2D
	if texture == null:
		return
	sprite.texture = texture
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.hframes = 6
	sprite.vframes = 6
	sprite.scale = Vector2.ONE * 0.55
	_ANIMATION_TIMELINE.align_soles(sprite, $CollisionShape2D, 140.0)

func _physics_process(delta: float) -> void:
	if _is_dead:
		return
	_attack_timer = max(_attack_timer - delta, 0.0)
	_slide_cooldown = maxf(_slide_cooldown - delta, 0.0)

	# 保底玩家检测
	var rider := SceneManager.current_rider()
	if _player != rider:
		_player = null
		if rider != null and global_position.distance_squared_to(rider.global_position) <= detect_range * detect_range:
			_player = rider

	# Apply gravity
	if not is_on_floor():
		velocity.y += gravity * delta

	match state:
		State.PATROL:
			_do_patrol(delta)
		State.CHASE:
			_do_chase(delta)
		State.ATTACK_WINDUP:
			_do_attack_windup(delta)
		State.ATTACK_ACTIVE:
			_do_attack_active(delta)
		State.ATTACK_RECOVERY:
			_do_attack_recovery(delta)
		State.SLIDE_WINDUP:
			_do_slide_windup(delta)
		State.SLIDE_MOVE:
			_do_slide_move(delta)
		State.SLIDE_RECOVERY:
			_do_slide_recovery(delta)
		State.BRACE:
			_do_brace(delta)
		State.OBSERVE:
			_do_observe(delta)
		State.HURT:
			_do_hurt(delta)

	if state not in [State.PATROL,State.HURT] and not _COMBAT_RULES.has_footing_ahead(self,int(signf(velocity.x))):
		velocity.x = 0.0
	move_and_slide()
	# During spacing the guard keeps the shield toward the rider.
	if absf(velocity.x) > 0.1 and state == State.PATROL:
		_set_facing(velocity.x)
	_stance.walk(self, state in [State.PATROL, State.CHASE], 32.0, delta)
	_update_weight_transfer(delta)

# ── Patrol ─────────────────────────────────────────────────
func _update_weight_transfer(delta: float) -> void:
	if sprite == null or sprite.texture == null:
		return
	var t := 1.0
	match state:
		State.ATTACK_WINDUP: t = 0.48 * (1-clampf(_attack_action_timer/slash_windup,0,1))
		State.ATTACK_ACTIVE: t = lerpf(0.48,0.72,1-clampf(_attack_action_timer/slash_active,0,1))
		State.ATTACK_RECOVERY: t = lerpf(0.72,1.0,1-clampf(_attack_action_timer/slash_recovery,0,1))
	var tilt := _facing_dir * _SWING.sample(t) * 0.14
	var load := 0.0
	if state in [State.PATROL,State.CHASE]:
		if is_zero_approx(velocity.x):
			_stance.end_step(sprite,140)
			sprite.frame = 0
		else:
			var key: int = WALK[roundi(_stance.stride * WALK.size()) % WALK.size()]
			_stance.step_pose(sprite, STEP_SHEET, STEP_FEET, STEP_SIZE/0.55, key)
		var step := fmod(_stance.stride * 2.0, 1.0)
		load = 0.055*sin(PI*step)*minf(absf(velocity.x)/75.0,1.0)
	elif state in [State.ATTACK_WINDUP,State.ATTACK_ACTIVE,State.ATTACK_RECOVERY]:
		load = 0.09*sin(PI*t)
	elif state == State.SLIDE_WINDUP:
		load = 0.12*smoothstep(0,1,1-_attack_action_timer/slide_windup)
	elif state == State.SLIDE_MOVE:
		var push := 1-_attack_action_timer/slide_duration
		load = 0.12*(1-smoothstep(0,0.6,push))
		tilt = _slide_dir*0.16*sin(push*PI)
	elif state == State.SLIDE_RECOVERY:
		load = 0.08*sin(PI*clampf(_attack_action_timer/slide_recovery,0,1))
	elif state == State.BRACE:
		var draw := sin(PI*clampf(1.0-_attack_action_timer/BRACE_TIME,0,1))
		tilt = _facing_dir*0.19*draw
		load = draw*0.14
	elif state == State.HURT:
		tilt = -_facing_dir * 0.06 * (_hurt_timer / _hurt_duration)
	_stance.sample_ground(self, $CollisionShape2D)
	_stance.plant_on_snow(sprite, $CollisionShape2D, 140, Vector2.ONE * 0.55, tilt, load, delta, 0.35)

func _do_patrol(delta: float) -> void:
	_patrol_dir = _COMBAT_RULES.patrol_direction(self, _patrol_dir, patrol_range)
	velocity.x = move_toward(velocity.x,move_speed*_patrol_dir,420.0*delta)

	# Check for player in detect range
	if _player and global_position.distance_to(_player.global_position) <= detect_range \
			and _COMBAT_RULES.can_chase(self, _player, patrol_range):
		state = State.CHASE
		_chase_elapsed = 0.0

# ── Chase ──────────────────────────────────────────────────
func _do_chase(delta: float) -> void:
	if not is_instance_valid(_player):
		state = State.PATROL
		return
	if not _COMBAT_RULES.can_chase(self, _player, patrol_range):
		_return_to_patrol()
		return
	_chase_elapsed += delta
	if _chase_elapsed >= 2.2:
		_stance.end_step(sprite,140)
		state = State.OBSERVE
		_attack_action_timer = 0.35
		_chase_elapsed = 0.0
		velocity.x = 0.0
		return

	var dist := global_position.distance_to(_player.global_position)

	# Lost player
	if dist > detect_range * 1.5:
		state = State.PATROL
		return

	# In attack range — 只比较横向距离，且纵向距离不超过50px
	var offset := _trail_offset()
	var x_dist := absf(offset.x)
	var y_dist := absf(offset.y)
	if x_dist <= attack_range * 0.7 and y_dist <= 43.0 and _attack_timer <= 0.0 and _clear_blade_line():
		_start_attack()
		return
	if not allow_slide_step and _slide_cooldown <= 0.0 and is_on_floor() \
			and x_dist >= 78 and x_dist <= 160 and y_dist < 42 \
			and _player.velocity.x*signf(offset.x) < -205 and _clear_blade_line():
		_start_brace()
		return
	if allow_slide_step and _slide_cooldown <= 0.0 and x_dist >= 82.0 and x_dist <= 176.0 \
			and y_dist <= 56.0 and _clear_blade_line():
		_start_slide_step()
		return
	if _attack_timer > 0.0 and x_dist < 72.0:
		var spacing_delta_x := _player.global_position.x - global_position.x
		_set_facing(spacing_delta_x)
		velocity.x = _COMBAT_RULES.get_spacing_velocity(
			spacing_delta_x, 48.0, 72.0, chase_speed * 0.30, chase_speed * 0.40
		)
		return

	if is_on_wall() and is_on_floor() and get_wall_normal().x * (_player.global_position.x-global_position.x) < 0:
		_return_to_patrol()
		velocity.x = 0.0
		return

	var dir: float = sign(_player.global_position.x - global_position.x)
	_set_facing(dir)
	velocity.x = move_toward(velocity.x,dir*chase_speed,660.0*delta)

# ── Attack ─────────────────────────────────────────────────
func _gather_step(elapsed: float, duration: float) -> void:
	var keys := [_entry_frame,6,7,8,9,10,11,12,13,14,14] if _entry_frame in [1,5] else [_entry_frame,30,31,32,9,10,11,12,13,14,14]
	_ANIMATION_TIMELINE.apply(sprite,keys,elapsed,duration)

func _start_attack() -> void:
	_stance.end_step(sprite,140)
	_entry_frame = sprite.frame
	_face_player()
	state = State.ATTACK_WINDUP
	_attack_action_timer = slash_windup
	_attack_hit_done = false
	attack_area.monitoring = false

func _do_attack_windup(delta: float) -> void:
	_gather_step(slash_windup-_attack_action_timer,slash_windup)
	if _telegraph != null:
		_telegraph.rotation = _trail_angle()
		_telegraph.gather(Vector2(0, 21), 1.0 - _attack_action_timer / slash_windup, 0.62)
	_attack_action_timer -= delta
	velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
	if _attack_action_timer <= 0.0:
		if _telegraph != null:
			_telegraph.hide_warning()
		state = State.ATTACK_ACTIVE
		SoundManager.play_enemy_action(self, SoundManager.Action.SWISH)
		_attack_action_timer = slash_active
		sprite.frame = 14

func _do_attack_active(delta: float) -> void:
	_attack_action_timer -= delta
	var progress := clampf(1.0-_attack_action_timer/slash_active,0,1)
	_ANIMATION_TIMELINE.apply(sprite,[14,15,16,17,18,19,3,3],progress,1.0)
	attack_area.monitoring = progress >= HIT_START and progress < 1.0
	velocity.x = _facing_dir * 52.0
	_try_apply_slash_hit()
	if _attack_action_timer <= 0.0:
		attack_area.monitoring = false
		state = State.ATTACK_RECOVERY
		_attack_action_timer = slash_recovery
		_attack_timer = attack_cooldown

func _do_attack_recovery(delta: float) -> void:
	_ANIMATION_TIMELINE.apply(sprite,[3,21,22,23,24,25,26,27,28,0],slash_recovery-_attack_action_timer,slash_recovery)
	_attack_action_timer -= delta
	if is_instance_valid(_player):
		var recover_delta_x := _player.global_position.x - global_position.x
		velocity.x = _COMBAT_RULES.get_recovery_velocity(
			velocity.x, recover_delta_x, slash_recovery - _attack_action_timer,
			slash_recovery, 68.0, 54.0, delta
		)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 620.0 * delta)
	if _attack_action_timer <= 0.0:
		state = State.CHASE if is_instance_valid(_player) else State.PATROL

func _start_brace() -> void:
	_stance.end_step(sprite,140)
	_face_player()
	_entry_frame = sprite.frame
	state = State.BRACE
	_attack_action_timer = BRACE_TIME
	_slide_cooldown = 2.45
	attack_area.monitoring = false

func _do_brace(delta: float) -> void:
	_attack_action_timer -= delta
	var t := clampf(1-_attack_action_timer/BRACE_TIME,0,1)
	_ANIMATION_TIMELINE.apply(sprite,[_entry_frame,0,30,31,32,32,32,32,31,30,0],t,1.0)
	velocity.x = -_facing_dir*68.0*sin(PI*t)
	if _attack_action_timer <= 0:
		if _is_player_in_attack_cone():
			_start_attack()
		else:
			state = State.OBSERVE
			_attack_action_timer = 0.35

func _start_slide_step() -> void:
	_stance.end_step(sprite,140)
	_entry_frame = sprite.frame
	_face_player()
	state = State.SLIDE_WINDUP
	_attack_action_timer = slide_windup
	_slide_dir = _facing_dir
	_slide_entry_speed = velocity.x
	attack_area.monitoring = false

func _do_slide_windup(delta: float) -> void:
	_gather_step(slide_windup-_attack_action_timer,slide_windup)
	if _telegraph != null:
		_telegraph.rotation = _trail_angle()
		_telegraph.gather(Vector2(0, 21), 1.0 - _attack_action_timer / slide_windup, 0.62)
	_attack_action_timer -= delta
	velocity.x = _slide_entry_speed * smoothstep(0.35,1.0,_attack_action_timer/slide_windup)
	if _attack_action_timer <= 0.0:
		if _telegraph != null:
			_telegraph.hide_warning()
		state = State.SLIDE_MOVE
		SoundManager.play_enemy_action(self, SoundManager.Action.RUSH)
		_attack_action_timer = slide_duration

func _do_slide_move(delta: float) -> void:
	_ANIMATION_TIMELINE.apply(sprite, [14,15,16,17,18,19,3], slide_duration - _attack_action_timer, slide_duration)
	_attack_action_timer -= delta
	# Differentiate a smoothstep displacement so the push keeps its old reach.
	var a := clampf(1-(_attack_action_timer+delta)/slide_duration,0,1)
	var b := clampf(1-_attack_action_timer/slide_duration,0,1)
	velocity.x = _slide_dir * slide_speed * (smoothstep(0,1,b)-smoothstep(0,1,a)) * slide_duration / maxf(delta,0.0001)
	attack_area.monitoring = false
	if _attack_action_timer <= 0.0 or is_on_wall():
		state = State.SLIDE_RECOVERY
		_attack_action_timer = slide_recovery
		_slide_cooldown = 1.4

func _do_slide_recovery(delta: float) -> void:
	_ANIMATION_TIMELINE.apply(sprite, [3,21,22,23,24,25,26,27,28,0], slide_recovery - _attack_action_timer, slide_recovery)
	_attack_action_timer -= delta
	velocity.x = move_toward(velocity.x, 0.0, 780.0 * delta)
	if _attack_action_timer <= 0.0:
		state = State.CHASE if is_instance_valid(_player) else State.PATROL

func _do_observe(delta: float) -> void:
	_ANIMATION_TIMELINE.apply(sprite, [0,30,31,32,31,30,0], 0.35 - _attack_action_timer, 0.35)
	_attack_action_timer -= delta
	velocity.x = 0.0
	if _attack_action_timer <= 0.0:
		state = State.CHASE if is_instance_valid(_player) else State.PATROL

func _return_to_patrol() -> void:
	_player = null
	state = State.PATROL
	_chase_elapsed = 0.0
	var return_dir := _COMBAT_RULES.get_return_direction(self)
	if not is_zero_approx(return_dir):
		_patrol_dir = int(return_dir)

func _try_apply_slash_hit() -> void:
	if _attack_hit_done or state != State.ATTACK_ACTIVE or not attack_area.monitoring:
		return
	if is_instance_valid(_player) and _is_player_in_attack_cone():
		_attack_hit_done = true
		_player.take_damage(attack_damage, global_position, "雪人冰刃横斩")

func _start_hurt(sequence: Array, duration: float) -> void:
	_stance.end_step(sprite, 140)
	attack_area.set_deferred("monitoring", false)
	if _telegraph != null:
		_telegraph.hide_warning()
	_reaction = sequence
	_hurt_duration = duration
	_hurt_timer = duration
	state = State.HURT

func _do_hurt(delta: float) -> void:
	_hurt_timer -= delta
	velocity.x = move_toward(velocity.x, 0.0, 700.0 * delta)
	if _hurt_timer <= 0.0:
		_stance.end_step(sprite, 140)
		state = State.CHASE if is_instance_valid(_player) else State.PATROL
		return
	var cell := _ANIMATION_TIMELINE.frame_at(_reaction, _hurt_duration - _hurt_timer, _hurt_duration)
	_stance.planted_pose(sprite, REACTIONS, SUPPORT, STEP_SIZE / 0.55, 0, cell)

func _face_player() -> void:
	if is_instance_valid(_player):
		_set_facing(_player.global_position.x - global_position.x)

func _set_facing(direction: float) -> void:
	if direction == 0.0:
		return
	_facing_dir = sign(direction)
	if sprite != null:
		sprite.flip_h = _facing_dir < 0.0
	if attack_area != null:
		attack_area.position.x = absf(attack_area.position.x) * _facing_dir

func _is_player_in_attack_cone() -> bool:
	if not is_instance_valid(_player):
		return false
	var offset := _trail_offset()
	var x_dist := absf(offset.x)
	var y_dist := absf(offset.y)
	if x_dist > attack_range or y_dist > 43.0 or not _clear_blade_line():
		return false
	return x_dist <= 8.0 or sign(offset.x) == _facing_dir

func _trail_offset() -> Vector2:
	return (_player.global_position-global_position).rotated(-_trail_angle())

func _trail_angle() -> float:
	return Vector2.UP.angle_to(get_floor_normal()) if is_on_floor() else 0.0

func _clear_blade_line() -> bool:
	return _COMBAT_RULES.share_lane(self, _player)

# ── Damage / Death ─────────────────────────────────────────
func take_damage(amount: int, _hit_pos: Vector2 = Vector2.ZERO) -> void:
	if _is_dead:
		return
	_stance.end_step(sprite,140)
	# One shield contact during the planted part of the step. A crossed blade bypasses it.
	var blocked := state == State.BRACE and _attack_action_timer < 0.33 and _attack_action_timer > 0.075 \
			and _hit_pos != Vector2.ZERO and (_hit_pos.x-global_position.x)*_facing_dir > 0
	if blocked:
		amount = maxi(1,ceili(amount*0.67))
	hp -= amount
	_stance.recoil.kick(global_position.x - _hit_pos.x, 0.064 if blocked else 0.14)
	if hp <= 0:
		_die()
		return
	var dir := signf(global_position.x - _hit_pos.x) if _hit_pos != Vector2.ZERO else 1.0
	if state in [State.ATTACK_RECOVERY, State.SLIDE_RECOVERY]:
		# Finish the visible follow-through instead of flashing an idle frame.
		velocity.x = dir * 70.0
	else:
		velocity.x = dir * 150.0
		_start_hurt(BLOCK if blocked else FLINCH, 0.18)

func take_posture_damage(_amount: int, _hit_pos: Vector2 = Vector2.ZERO) -> bool:
	if _is_dead or state in [State.ATTACK_RECOVERY, State.SLIDE_RECOVERY]:
		return false
	_start_hurt(BREAK, 0.36)
	return true

func _die() -> void:
	_stance.end_step(sprite,140)
	_is_dead = true
	defeated.emit()
	state = State.DEAD
	attack_area.set_deferred("monitoring",false)
	if _telegraph != null:
		_telegraph.hide_warning()
	GameManager.gain_exp(exp_reward)
	var gold_amount: int = randi_range(gold_min, gold_max)
	GameManager.drop_gold(gold_amount, get_parent(), global_position)
	GameManager.on_enemy_killed()
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_method(_fall, 0.0, 1.0, 0.30)
	tween.parallel().tween_property(self, "modulate:a", 0.0, 0.25).set_delay(0.25)
	tween.tween_callback(queue_free)

func _fall(t: float) -> void:
	var cell := _ANIMATION_TIMELINE.frame_at(FALL, t, 1.0)
	_stance.planted_pose(sprite, REACTIONS, SUPPORT, STEP_SIZE / 0.55, 0, cell)
	_stance.plant_on_snow(sprite, $CollisionShape2D, 140, Vector2.ONE * 0.55,
		0.0, 0.0, get_physics_process_delta_time(), 0.75)

# ── Detect area callbacks ───────────────────────────────────
func _on_detect_area_body_entered(body: Node) -> void:
	if body.is_in_group("player") and _COMBAT_RULES.can_chase(self, body, patrol_range):
		_player = body
		if state == State.PATROL:
			state = State.CHASE

func _on_detect_area_body_exited(body: Node) -> void:
	if body == _player:
		_player = null
		if state in [State.PATROL, State.CHASE]:
			state = State.PATROL

# ── Attack hit callback ────────────────────────────────────
func _on_attack_area_body_entered(body: Node) -> void:
	if state != State.ATTACK_ACTIVE or _attack_hit_done:
		return
	if body.is_in_group("player"):
		_player = body as CharacterBody2D
	_try_apply_slash_hit()
