extends CharacterBody2D

const _HIT_EFFECT := preload("res://scenes/effects/HitEffect.tscn")
const _STAGE_SCALING := preload("res://scripts/systems/EnemyStageScaling.gd")
const _ATTACK_TELEGRAPH := preload("res://scripts/systems/BossAttackTelegraph.gd")
const _GENERATED_SHEET_PATH := "res://assets/generated/animation/pass_sentry.png"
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
var _facing_dir: float = 1.0
var _anim_name: String = ""
var _anim_timer: float = 0.0
var _anim_index: int = 0
var _is_dead: bool = false
var _chase_elapsed := 0.0
var _slide_cooldown := 0.8
var _slide_dir := 1.0

# State machine
enum State {
	PATROL, CHASE,
	ATTACK_WINDUP, ATTACK_ACTIVE, ATTACK_RECOVERY,
	SLIDE_WINDUP, SLIDE_MOVE, SLIDE_RECOVERY,
	OBSERVE, HURT, DEAD
}
var state: State = State.PATROL

@onready var sprite: Sprite2D = $Sprite2D
@onready var attack_area: Area2D = $AttackArea
@onready var detect_area: Area2D = $DetectArea

var _player: CharacterBody2D = null
var _telegraph: BossAttackTelegraph = null

const _ANIM_SEQUENCES := {
	"walk": [0, 1],
	"attack": [2,3], "hurt":[0], "dead":[2],
}
const _SWING := preload("res://assets/generated/animation/guard_weight_transfer.tres")

func _play_anim(anim_name: String, delta: float, frame_time: float = 0.14) -> void:
	if sprite == null or not _ANIM_SEQUENCES.has(anim_name):
		return
	if _anim_name != anim_name:
		_anim_name = anim_name
		_anim_timer = 0.0
		_anim_index = 0
	var frames: Array = _ANIM_SEQUENCES[anim_name]
	if frames.is_empty():
		return
	sprite.frame = int(frames[_anim_index % frames.size()])
	if frames.size() <= 1:
		return
	_anim_timer += delta
	if _anim_timer >= frame_time:
		_anim_timer = fmod(_anim_timer, frame_time)
		_anim_index = (_anim_index + 1) % frames.size()
		sprite.frame = int(frames[_anim_index])

func _snap_anim(anim_name: String) -> void:
	if sprite == null or not _ANIM_SEQUENCES.has(anim_name):
		return
	var frames: Array = _ANIM_SEQUENCES[anim_name]
	if not frames.is_empty():
		sprite.frame = int(frames[0])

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
	sprite.hframes = 4
	sprite.vframes = 1
	sprite.scale = Vector2.ONE * 0.55
	_ANIMATION_TIMELINE.align_soles(sprite, $CollisionShape2D, 140.0)

func _physics_process(delta: float) -> void:
	if _is_dead:
		return
	_attack_timer = max(_attack_timer - delta, 0.0)
	_slide_cooldown = maxf(_slide_cooldown - delta, 0.0)

	# 保底玩家检测
	if not is_instance_valid(_player):
		for node in get_tree().get_nodes_in_group("player"):
			if global_position.distance_to(node.global_position) <= detect_range:
				_player = node
				break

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
		State.OBSERVE:
			_do_observe(delta)
		State.HURT:
			_do_hurt(delta)

	move_and_slide()
	_update_weight_transfer(delta)

	# Flip sprite to face movement direction
	if absf(velocity.x) > 0.1 and state not in [State.ATTACK_WINDUP, State.ATTACK_ACTIVE, State.ATTACK_RECOVERY]:
		_set_facing(velocity.x)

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
		var step := clampf(_anim_timer/(0.18 if state==State.PATROL else 0.12),0,1)
		load = 0.055*sin(PI*step)*minf(absf(velocity.x)/75.0,1.0)
	elif state in [State.ATTACK_WINDUP,State.ATTACK_ACTIVE,State.ATTACK_RECOVERY]:
		load = 0.09*sin(PI*t)
	elif state == State.HURT:
		tilt = -_facing_dir*0.14
	_stance.sample_ground(self, $CollisionShape2D)
	_stance.plant_on_snow(sprite, $CollisionShape2D, 140, Vector2.ONE * 0.55, tilt, load, delta, 0.35)

func _do_patrol(delta: float) -> void:
	_play_anim("walk", delta, 0.18)
	_patrol_dir = _COMBAT_RULES.patrol_direction(self, _patrol_dir, patrol_range)
	velocity.x = move_toward(velocity.x,move_speed*_patrol_dir,420.0*delta)

	# Check for player in detect range
	if _player and global_position.distance_to(_player.global_position) <= detect_range \
			and _COMBAT_RULES.can_chase(self, _player, patrol_range):
		state = State.CHASE
		_chase_elapsed = 0.0

# ── Chase ──────────────────────────────────────────────────
func _do_chase(delta: float) -> void:
	_play_anim("walk", delta, 0.12)
	if not is_instance_valid(_player):
		state = State.PATROL
		return
	if not _COMBAT_RULES.can_chase(self, _player, patrol_range):
		_return_to_patrol()
		return
	_chase_elapsed += delta
	if _chase_elapsed >= 2.2:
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
	var x_dist := absf(_player.global_position.x - global_position.x)
	var y_dist := absf(_player.global_position.y - global_position.y)
	if x_dist <= attack_range * 0.7 and y_dist <= 50.0 and _attack_timer <= 0.0:
		_start_attack()
		return
	if allow_slide_step and _slide_cooldown <= 0.0 and x_dist >= 82.0 and x_dist <= 176.0 \
			and y_dist <= 56.0:
		_start_slide_step()
		return
	if _attack_timer > 0.0 and x_dist < 72.0:
		var spacing_delta_x := _player.global_position.x - global_position.x
		_set_facing(spacing_delta_x)
		velocity.x = _COMBAT_RULES.get_spacing_velocity(
			spacing_delta_x, 48.0, 72.0, chase_speed * 0.30, chase_speed * 0.40
		)
		return

	# 碰墙时跳跃避免卡死
	if is_on_wall() and is_on_floor():
		velocity.y = -380.0

	var dir: float = sign(_player.global_position.x - global_position.x)
	_set_facing(dir)
	velocity.x = move_toward(velocity.x,dir*chase_speed,660.0*delta)

# ── Attack ─────────────────────────────────────────────────
func _start_attack() -> void:
	_face_player()
	state = State.ATTACK_WINDUP
	_attack_action_timer = slash_windup
	_attack_hit_done = false
	attack_area.monitoring = false
	velocity.x = 0.0
	if _telegraph != null:
		_telegraph.show_forward(_facing_dir, attack_range + 24.0, "", -18.0)

func _do_attack_windup(delta: float) -> void:
	_ANIMATION_TIMELINE.apply(sprite, [0,1,2,2], slash_windup-_attack_action_timer, slash_windup)
	_attack_action_timer -= delta
	velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
	if _attack_action_timer <= 0.0:
		if _telegraph != null:
			_telegraph.hide_warning()
		state = State.ATTACK_ACTIVE
		SoundManager.play_enemy_action(self, SoundManager.Action.SWISH)
		_attack_action_timer = slash_active
		sprite.frame = 3
		attack_area.monitoring = true
		_try_apply_slash_hit()

func _do_attack_active(delta: float) -> void:
	sprite.frame = 3
	_attack_action_timer -= delta
	velocity.x = _facing_dir * 52.0
	_try_apply_slash_hit()
	if _attack_action_timer <= 0.0:
		attack_area.monitoring = false
		state = State.ATTACK_RECOVERY
		_attack_action_timer = slash_recovery
		_attack_timer = attack_cooldown

func _do_attack_recovery(delta: float) -> void:
	_ANIMATION_TIMELINE.apply(sprite,[3,3,1,0],slash_recovery-_attack_action_timer,slash_recovery)
	_attack_action_timer -= delta
	if is_instance_valid(_player):
		var recover_delta_x := _player.global_position.x - global_position.x
		if _attack_action_timer < slash_recovery*0.45:
			_set_facing(recover_delta_x)
		velocity.x = _COMBAT_RULES.get_recovery_velocity(
			velocity.x, recover_delta_x, slash_recovery - _attack_action_timer,
			slash_recovery, 68.0, 54.0, delta
		)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 620.0 * delta)
	if _attack_action_timer <= 0.0:
		state = State.CHASE if is_instance_valid(_player) else State.PATROL

func _start_slide_step() -> void:
	_face_player()
	state = State.SLIDE_WINDUP
	_attack_action_timer = slide_windup
	_slide_dir = _facing_dir
	velocity.x = 0.0
	attack_area.monitoring = false
	if _telegraph != null:
		_telegraph.show_forward(_slide_dir, 74.0, "", -8.0)

func _do_slide_windup(delta: float) -> void:
	_ANIMATION_TIMELINE.apply(sprite, [0, 2], slide_windup - _attack_action_timer, slide_windup)
	_attack_action_timer -= delta
	velocity.x = 0.0
	if _attack_action_timer <= 0.0:
		if _telegraph != null:
			_telegraph.hide_warning()
		state = State.SLIDE_MOVE
		SoundManager.play_enemy_action(self, SoundManager.Action.RUSH)
		_attack_action_timer = slide_duration

func _do_slide_move(delta: float) -> void:
	_ANIMATION_TIMELINE.apply(sprite, [2, 1, 3], slide_duration - _attack_action_timer, slide_duration)
	_attack_action_timer -= delta
	velocity.x = _slide_dir * slide_speed
	attack_area.monitoring = false
	if _attack_action_timer <= 0.0 or is_on_wall():
		state = State.SLIDE_RECOVERY
		_attack_action_timer = slide_recovery
		_slide_cooldown = 1.4

func _do_slide_recovery(delta: float) -> void:
	_ANIMATION_TIMELINE.apply(sprite, [3, 1, 0], slide_recovery - _attack_action_timer, slide_recovery)
	_attack_action_timer -= delta
	velocity.x = move_toward(velocity.x, 0.0, 780.0 * delta)
	if _attack_action_timer <= 0.0:
		state = State.CHASE if is_instance_valid(_player) else State.PATROL

func _do_observe(delta: float) -> void:
	_ANIMATION_TIMELINE.apply(sprite, [0, 2, 0], 0.35 - _attack_action_timer, 0.35)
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
	if _attack_hit_done or state != State.ATTACK_ACTIVE:
		return
	if is_instance_valid(_player) and _is_player_in_attack_cone():
		_attack_hit_done = true
		_player.take_damage(attack_damage, global_position, "雪人冰刃横斩")

func _do_hurt(delta: float) -> void:
	_play_anim("hurt", delta)
	_hurt_timer -= delta
	velocity.x = move_toward(velocity.x, 0.0, 700.0 * delta)
	if _hurt_timer <= 0.0:
		state = State.CHASE if is_instance_valid(_player) else State.PATROL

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
	var offset := _player.global_position - global_position
	var x_dist := absf(offset.x)
	var y_dist := absf(offset.y)
	if x_dist > attack_range or y_dist > 54.0:
		return false
	return x_dist <= 8.0 or sign(offset.x) == _facing_dir

# ── Damage / Death ─────────────────────────────────────────
func take_damage(amount: int, _hit_pos: Vector2 = Vector2.ZERO) -> void:
	if _is_dead:
		return
	hp -= amount
	# 受击粒子特效
	var fx: GPUParticles2D = _HIT_EFFECT.instantiate()
	get_parent().add_child(fx)
	fx.global_position = global_position
	fx.emitting = true
	var t_fx := get_tree().create_timer(0.5)
	t_fx.timeout.connect(func(): if is_instance_valid(fx): fx.queue_free())
	if hp <= 0:
		_die()
	else:
		if _telegraph != null:
			_telegraph.hide_warning()
		_snap_anim("hurt")
		# Brief stagger: push back
		var dir: float = sign(global_position.x - (_hit_pos.x if _hit_pos != Vector2.ZERO else global_position.x - 1.0))
		velocity.x = dir * 150.0
		attack_area.monitoring = false
		if state in [State.ATTACK_RECOVERY, State.SLIDE_RECOVERY]:
			velocity.x = move_toward(velocity.x, 0.0, 80.0)
		else:
			_hurt_timer = 0.18
			state = State.HURT

func take_posture_damage(_amount: int, _hit_pos: Vector2 = Vector2.ZERO) -> void:
	if _is_dead or state in [State.ATTACK_RECOVERY, State.SLIDE_RECOVERY]:
		return
	attack_area.monitoring = false
	_hurt_timer = 0.36
	state = State.HURT

func _die() -> void:
	_is_dead = true
	state = State.DEAD
	attack_area.monitoring = false
	if _telegraph != null:
		_telegraph.hide_warning()
	_snap_anim("dead")
	GameManager.gain_exp(exp_reward)
	var gold_amount: int = randi_range(gold_min, gold_max)
	GameManager.drop_gold(gold_amount, get_parent(), global_position)
	GameManager.on_enemy_killed()
	# Fade out then free
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.5)
	tween.tween_callback(queue_free)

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
