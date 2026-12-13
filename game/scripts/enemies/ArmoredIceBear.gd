extends CharacterBody2D

const _HIT_EFFECT := preload("res://scenes/effects/HitEffect.tscn")
const _PLACEHOLDER_VISUALS := preload("res://scripts/systems/BossPlaceholderVisuals.gd")
const _STAGE_SCALING := preload("res://scripts/systems/EnemyStageScaling.gd")
const POSES := preload("res://scripts/systems/KeeperPoses.gd")
const BRACE := preload("res://assets/generated/animation/bear_ice_brace.webp")
const STEP_SHEET := preload("res://assets/generated/animation/armored_bear_run.webp")
const STEP_SIZE := 0.294
const SWIPE_SHEET := preload("res://assets/generated/animation/armored_bear_swipe.webp")
const SWIPE_SIZE := 0.292
# Anchor the rear paw as the other shoulder rises, not the tip of the ice arc.
const SWIPE_FEET := [Vector2(189,386),Vector2(188,384),Vector2(188,387),Vector2(187,387),
	Vector2(186,377),Vector2(187,376),Vector2(182,377),Vector2(181,377)]
const STEP_FEET := [Vector2(207,353),Vector2(211,354),Vector2(214,355),Vector2(218,353),
	Vector2(217,352),Vector2(206,350),Vector2(203,350),Vector2(207,353)]
const BASE := preload("res://assets/generated/animation/armored_bear_motion.webp")
const _HIDDEN_CHALLENGE_FLAG := "armored_bear_hidden_challenge_complete"
const _ATTACK_TELEGRAPH := preload("res://scripts/systems/BossAttackTelegraph.gd")
const _COMBAT_RULES := preload("res://scripts/systems/EnemyCombatRules.gd")
const _ANIMATION_TIMELINE := preload("res://scripts/systems/EnemyAnimationTimeline.gd")

@export var max_hp: int = 120
@export var swipe_damage: int = 16
@export var charge_damage: int = 24
@export var move_speed: float = 62.0
@export var charge_speed: float = 285.0
@export var gravity: float = 980.0
@export var patrol_range: float = 110.0
@export var detect_range: float = 360.0
@export var melee_range: float = 58.0
@export var charge_range_min: float = 120.0
@export var charge_range_max: float = 260.0
@export var charge_cooldown: float = 3.2
@export var exp_reward: int = 44
@export var gold_min: int = 8
@export var gold_max: int = 12
@export var charge_windup: float = 0.65
@export var charge_max_duration: float = 1.10
@export var charge_recovery: float = 0.55
@export var wall_stagger: float = 0.90
@export var swipe_windup: float = 0.35
@export var swipe_active: float = 0.16
@export var swipe_recovery: float = 0.55

var hp: int = max_hp
var _patrol_dir: int = 1
var _charge_timer: float = 1.6
var _state_timer: float = 0.0
var _facing_dir: float = 1.0
var _is_dead: bool = false
var _attack_hit_done := false
var _telegraph: BossAttackTelegraph = null
var _locked_attack_dir := 1.0

enum State {
	PATROL, CHASE,
	CHARGE_WINDUP, CHARGING, CHARGE_STOP, WALL_STAGGER,
	SWIPE_WINDUP, SWIPE, SWIPE_RECOVERY,
	HURT, DEAD
}
var state: State = State.PATROL

@onready var sprite: Sprite2D = $Sprite2D
@onready var attack_area: Area2D = $AttackArea
@onready var charge_area: Area2D = $ChargeArea
@onready var detect_area: Area2D = $DetectArea

var _player: CharacterBody2D = null

const FRAME_HURT := 9
const FRAME_DEAD := 11

var _stance := _ANIMATION_TIMELINE.new()

func _ready() -> void:
	floor_snap_length = 5.0
	_apply_stage_scaling()
	add_to_group("enemy")
	_ensure_placeholder_visuals()
	_apply_generated_sprite_sheet()
	_set_facing(1.0)
	attack_area.monitoring = false
	charge_area.monitoring = false
	set_collision_layer_value(1, false)
	set_collision_layer_value(3, true)
	attack_area.set_collision_mask_value(1, false)
	attack_area.set_collision_mask_value(2, true)
	charge_area.set_collision_mask_value(1, false)
	charge_area.set_collision_mask_value(2, true)
	detect_area.set_collision_mask_value(1, false)
	detect_area.set_collision_mask_value(2, true)
	_telegraph = _ATTACK_TELEGRAPH.new()
	_telegraph.boss_audio = false
	add_child(_telegraph)
	_COMBAT_RULES.register_spawn(self)

func _apply_stage_scaling() -> void:
	_STAGE_SCALING.apply(self, [&"swipe_damage", &"charge_damage"])
	hp = max_hp

func _ensure_placeholder_visuals() -> void:
	if sprite != null and sprite.texture == null:
		sprite.texture = _PLACEHOLDER_VISUALS.make_armored_ice_bear_body()

func _apply_generated_sprite_sheet() -> void:
	if sprite == null:
		return
	sprite.texture = BASE
	sprite.hframes = 12
	sprite.vframes = 5
	sprite.scale = Vector2(0.46, 0.46)
	_ANIMATION_TIMELINE.align_soles(sprite, $CollisionShape2D, 217.0)

var _step_frame := 0

func _change_state(new_state: State) -> void:
	if new_state != State.CHARGING: _stance.end_step(sprite,217)
	var walking := state in [State.PATROL, State.CHASE]
	_step_frame = sprite.frame if walking and sprite else 0
	if not walking or new_state not in [State.PATROL, State.CHASE]:
		_state_timer = 0.0
	state = new_state
	_update_visual()

func _physics_process(delta: float) -> void:
	if _is_dead:
		return

	_state_timer += delta
	_charge_timer = max(_charge_timer - delta, 0.0)

	if not is_instance_valid(_player):
		for node in get_tree().get_nodes_in_group("player"):
			if _can_notice(node):
				_player = node
				break

	if not is_on_floor():
		velocity.y += gravity * delta

	match state:
		State.PATROL:
			_do_patrol()
		State.CHASE:
			_do_chase()
		State.CHARGE_WINDUP:
			if _telegraph != null:
				_telegraph.rotation = _trail_angle()
				_telegraph.gather(Vector2(0, 26), _state_timer / charge_windup, 0.87)
			# Drag the rear paw into the snow. No extra hitbox during the preparation.
			var draw := smoothstep(0.08, charge_windup*0.85, _state_timer)
			velocity.x = -_locked_attack_dir * 87.0 * sin(PI * draw)
			if _state_timer >= charge_windup:
				_set_facing(_locked_attack_dir)
				if _telegraph != null:
					_telegraph.hide_warning()
				charge_area.monitoring = true
				_attack_hit_done = false
				velocity.x = _locked_attack_dir * charge_speed * 0.40
				_change_state(State.CHARGING)
				SoundManager.play_enemy_action(self, SoundManager.Action.RUSH)
		State.CHARGING:
			var push := lerpf(0.40,1.0,smoothstep(0.0,0.16,_state_timer))
			var stop := smoothstep(charge_max_duration-0.17,charge_max_duration,_state_timer)
			velocity.x = _locked_attack_dir * charge_speed * push * (1.0-stop*0.7)
			if is_on_wall():
				charge_area.monitoring = false
				_charge_timer = charge_cooldown
				_change_state(State.WALL_STAGGER)
			elif _state_timer >= charge_max_duration:
				charge_area.monitoring = false
				_charge_timer = charge_cooldown
				_change_state(State.CHARGE_STOP)
		State.CHARGE_STOP:
			_reposition_during_recovery(delta, charge_recovery, 92.0, 68.0)
			if _state_timer >= charge_recovery:
				_change_state(State.CHASE)
		State.WALL_STAGGER:
			velocity.x = move_toward(velocity.x, 0.0, 1100.0 * delta)
			if _state_timer >= wall_stagger:
				_change_state(State.CHASE)
		State.SWIPE_WINDUP:
			if _telegraph != null:
				_telegraph.rotation = _trail_angle()
				_telegraph.gather(Vector2(0, 26), _state_timer / swipe_windup, 0.87)
			velocity.x = 0.0
			if _state_timer >= swipe_windup:
				if _telegraph != null:
					_telegraph.hide_warning()
				attack_area.monitoring = true
				_attack_hit_done = false
				_change_state(State.SWIPE)
				SoundManager.play_enemy_action(self, SoundManager.Action.HEAVY)
		State.SWIPE:
			velocity.x = 0.0
			if _state_timer >= swipe_active:
				attack_area.monitoring = false
				_change_state(State.SWIPE_RECOVERY)
		State.SWIPE_RECOVERY:
			_reposition_during_recovery(delta, swipe_recovery, 82.0, 58.0)
			if _state_timer >= swipe_recovery:
				_change_state(State.CHASE)
		State.HURT:
			velocity.x = move_toward(velocity.x, 0.0, 650.0 * delta)
			if _state_timer >= 0.24:
				_change_state(State.CHASE)

	if not is_zero_approx(velocity.x) and not _COMBAT_RULES.has_footing_ahead(self, int(signf(velocity.x))):
		velocity.x = 0.0
		if state == State.CHARGING:
			charge_area.monitoring = false
			_charge_timer = charge_cooldown
			_change_state(State.CHARGE_STOP)
	move_and_slide()
	if sprite != null and velocity.x != 0.0 and state in [State.PATROL, State.CHARGING]:
		_set_facing(velocity.x)
	if state == State.CHARGING:
		_stance.walk(self, _state_timer >= 0.15, 102.0, delta)
	else:
		_stance.walk(self, state in [State.PATROL, State.CHASE], 40.0, delta)
	_update_visual()
	if sprite.hframes == 12 or sprite.texture in [STEP_SHEET, SWIPE_SHEET]:
		_stance.sample_ground(self, $CollisionShape2D)
		var press := 0.0
		var lean := 0.0
		if state == State.CHASE and absf(velocity.x) < 1.0:
			press = 0.025 * sin(_state_timer * 5.8)
		elif state == State.CHARGE_WINDUP:
			var gather := clampf(_state_timer/charge_windup,0,1)
			press = 0.054*smoothstep(0,0.88,gather)
			lean = _locked_attack_dir*(0.13*smoothstep(0.53,1,gather)-0.075*sin(PI*gather))
		elif state == State.CHARGING:
			press = 0.054*(1.0-smoothstep(0,0.15,_state_timer)) + 0.025 * sin(_stance.stride * TAU)
			lean = _locked_attack_dir*lerpf(0.13,0.045,smoothstep(0,0.21,_state_timer))
		elif state == State.CHARGE_STOP:
			lean = -_locked_attack_dir*0.12*sin(PI*smoothstep(0.0,0.35,_state_timer))
		elif state == State.WALL_STAGGER:
			press = 0.13*(1.0-smoothstep(0,0.24,_state_timer))
		_stance.plant_on_snow(sprite, $CollisionShape2D, 217, Vector2.ONE * 0.46, lean, press, delta, 0.72)

func _incoming(target: Node2D) -> bool:
	# A fast approach is audible over the crest. Do not wake up on a quiet
	# arrival through the gate or follow a skier on the lower snowbed.
	if not target is CharacterBody2D or not target.is_on_floor(): return false
	var gap := target.global_position - global_position
	if absf(gap.x) > 480.0 or absf(gap.y) > 105.0 or target.velocity.x * signf(gap.x) >= -145.0:
		return false
	if not _COMBAT_RULES.can_chase(self,target,patrol_range): return false
	var eye := global_position + Vector2.UP * 27
	var hood := target.global_position + Vector2.UP * 20
	var ray := PhysicsRayQueryParameters2D.create(eye, hood, 1)
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()

func _brace(dir: float) -> void:
	_locked_attack_dir = dir
	_set_facing(dir)
	_change_state(State.CHARGE_WINDUP)

func _can_notice(target: Node2D) -> bool:
	# Reacquire inside the patrol, not at the longer pursuit threshold.
	# Otherwise a charge past the rider can cause a turn every few ticks.
	var home: Vector2 = get_meta("combat_spawn_position", global_position)
	if state == State.PATROL and absf(global_position.x-home.x) > patrol_range * 0.72:
		return false
	if _charge_timer <= 0.0 and _incoming(target): return true
	return global_position.distance_to(target.global_position) <= detect_range \
		and _COMBAT_RULES.can_chase(self, target, patrol_range) and _clear_lane(target)

func _do_patrol() -> void:
	_patrol_dir = _COMBAT_RULES.patrol_direction(self, _patrol_dir, patrol_range)
	velocity.x = move_speed * _patrol_dir
	if is_instance_valid(_player) and _can_notice(_player):
		_change_state(State.CHASE)

func _do_chase() -> void:
	if not is_instance_valid(_player):
		_change_state(State.PATROL)
		return
	if _charge_timer <= 0.0 and _incoming(_player) and absf(_player.global_position.x - global_position.x) >= charge_range_min:
		_brace(signf(_player.global_position.x - global_position.x))
		return
	if not _COMBAT_RULES.can_chase(self, _player, patrol_range) or not _clear_lane(_player):
		_player = null
		var return_dir := _COMBAT_RULES.get_return_direction(self)
		if not is_zero_approx(return_dir):
			_patrol_dir = int(return_dir)
		_change_state(State.PATROL)
		return
	var dist: float = global_position.distance_to(_player.global_position)
	if dist > detect_range * 1.5:
		_player = null
		_change_state(State.PATROL)
		return
	var dir: float = sign(_player.global_position.x - global_position.x)
	var lane := _trail_offset(_player)
	if absf(lane.x) <= melee_range and absf(lane.y) <= 56.0 and _clear_lane(_player):
		_locked_attack_dir = dir if not is_zero_approx(dir) else _facing_dir
		_set_facing(dir)
		_change_state(State.SWIPE_WINDUP)
		return
	if absf(lane.x) >= charge_range_min and absf(lane.x) <= charge_range_max and absf(lane.y) <= 64.0 and _charge_timer <= 0.0 and _clear_lane(_player):
		_brace(dir)
		return
	if is_on_wall() and is_on_floor() and get_wall_normal().x*dir < 0:
		_patrol_dir = -int(dir)
		_player = null
		_change_state(State.PATROL)
		return
	_set_facing(dir)
	# Don't hold an idle spacing band between the swipe and the minimum rush.
	if absf(lane.x) < charge_range_min and absf(lane.y) <= 56.0:
		velocity.x = move_toward(velocity.x, dir * move_speed, 660.0 * get_physics_process_delta_time())
	else:
		velocity.x = _COMBAT_RULES.get_spacing_velocity(
			_player.global_position.x - global_position.x, 70.0, 126.0,
			move_speed, move_speed * 0.72
		)

func _update_visual() -> void:
	if sprite == null:
		return
	# Both pages use the same 320x220 grid and paw row; the running loop
	# temporarily owns the sprite, so restore its grid before switching pages.
	if sprite.hframes == 12 and sprite.texture == BRACE and state not in [
			State.CHARGE_WINDUP, State.CHARGING, State.CHARGE_STOP, State.WALL_STAGGER]:
		sprite.texture = BASE
	match state:
		State.PATROL, State.CHASE:
			if state == State.CHASE and is_zero_approx(velocity.x) and is_zero_approx(fposmod(_stance.stride, 1.0)):
				POSES.quarter(sprite, "bear", [0,1,0], fposmod(_state_timer,1.12)/1.12)
			else:
				POSES.quarter(sprite, "bear", [0,1,2,3,0], _stance.stride)
		State.CHARGE_WINDUP:
			sprite.texture = BRACE
			sprite.frame = roundi(29 * clampf(_state_timer / charge_windup,0,1))
		State.CHARGING:
			if _state_timer < 0.15:
				sprite.texture = BRACE
				sprite.frame = 29 + roundi(11 * clampf(_state_timer/0.15,0,1))
			elif _state_timer < charge_max_duration-0.10:
				_stance.step_pose(sprite, STEP_SHEET, STEP_FEET, STEP_SIZE/0.46, 7)
			else:
				_stance.end_step(sprite,217)
				sprite.texture = BRACE
				sprite.frame = 40 + roundi(5 * smoothstep(charge_max_duration-0.10,charge_max_duration,_state_timer))
		State.CHARGE_STOP:
			sprite.texture = BRACE
			sprite.frame = 45 + roundi(14 * smoothstep(0,charge_recovery,_state_timer))
		State.WALL_STAGGER:
			sprite.texture = BRACE
			sprite.frame = 45 + roundi(14 * smoothstep(0.0,wall_stagger,_state_timer))
		State.SWIPE_WINDUP:
			var gather := swipe_windup * 0.32
			if _state_timer < gather:
				POSES.windup(sprite, [0,3], _state_timer, gather, _step_frame, "bear")
			else:
				var lift := inverse_lerp(gather, swipe_windup, _state_timer)
				_swipe_pose(mini(3, floori(lift * 4.5)))
		State.SWIPE:
			_swipe_pose(4 + mini(2, floori(3.0 * _state_timer / swipe_active)))
		State.SWIPE_RECOVERY:
			var settle := swipe_recovery * 0.30
			if _state_timer < settle:
				_swipe_pose(6 if _state_timer < settle * 0.25 else 7)
			else:
				_stance.end_step(sprite,217)
				POSES.quarter(sprite,"bear",[0,3,0],smoothstep(settle,swipe_recovery,_state_timer))
		State.HURT:
			sprite.frame = FRAME_HURT
		State.DEAD:
			sprite.frame = FRAME_DEAD

func _swipe_pose(cell: int) -> void:
	_stance.planted_pose(sprite, SWIPE_SHEET, SWIPE_FEET, SWIPE_SIZE / 0.46, 0, cell)

func _reposition_during_recovery(delta: float, duration: float, distance: float, speed: float) -> void:
	if not is_instance_valid(_player):
		velocity.x = move_toward(velocity.x, 0.0, 700.0 * delta)
		return
	var delta_x := _player.global_position.x - global_position.x
	if _state_timer >= duration * 0.82 and absf(delta_x) > 12.0:
		_set_facing(delta_x)
	velocity.x = _COMBAT_RULES.get_recovery_velocity(
		velocity.x, delta_x, _state_timer, duration, distance, speed, delta
	)

func _set_facing(direction: float) -> void:
	if direction == 0.0:
		return
	_facing_dir = sign(direction)
	if sprite != null:
		sprite.flip_h = _facing_dir < 0.0
	if attack_area != null:
		attack_area.position.x = absf(attack_area.position.x) * _facing_dir
	if charge_area != null:
		charge_area.position.x = absf(charge_area.position.x) * _facing_dir

func take_damage(amount: int, hit_pos: Vector2 = Vector2.ZERO) -> void:
	if _is_dead:
		return
	var actual: int = amount
	if sprite != null:
		var facing_right: bool = not sprite.flip_h
		var hit_from_front: bool = (hit_pos.x > global_position.x and facing_right) \
			or (hit_pos.x < global_position.x and not facing_right)
		if hit_from_front and state != State.CHARGING:
			actual = max(1, int(round(amount * 0.6)))
	hp -= actual
	var fx := _HIT_EFFECT.instantiate()
	get_parent().add_child(fx)
	fx.strike(global_position, hit_pos)
	if hp <= 0:
		_die()
		return
	var dir: float = sign(global_position.x - (hit_pos.x if hit_pos != Vector2.ZERO else global_position.x - 1.0))
	velocity.x = dir * 130.0
	attack_area.set_deferred("monitoring", false)
	charge_area.set_deferred("monitoring", false)
	if _telegraph != null:
		_telegraph.hide_warning()
	if sprite != null:
		_stance.end_step(sprite,217)
		sprite.texture = BASE
		sprite.frame = FRAME_HURT
	if state not in [State.CHARGE_STOP, State.WALL_STAGGER, State.SWIPE_RECOVERY]:
		_change_state(State.HURT)

func register_player_melee_hit(snowflow_ratio: float, persist_progress: bool = true) -> bool:
	if state != State.CHARGING or snowflow_ratio < 0.85 \
			or GameManager.has_story_flag(_HIDDEN_CHALLENGE_FLAG):
		return false
	GameManager.set_story_flag(_HIDDEN_CHALLENGE_FLAG, true)
	SnowOathManager.sync_progress_unlocks(true)
	NotificationManager.show_item_acquired(
		"破甲切线",
		"你在铠甲冰熊冲锋时用二档雪势正面打断了它。"
	)
	if persist_progress:
		SaveSystem.save()
	return true

func take_posture_damage(_amount: int, _hit_pos: Vector2 = Vector2.ZERO) -> void:
	if _is_dead or state in [State.CHARGE_STOP, State.WALL_STAGGER, State.SWIPE_RECOVERY]:
		return
	attack_area.set_deferred("monitoring", false)
	charge_area.set_deferred("monitoring", false)
	if _telegraph != null:
		_telegraph.hide_warning()
	_change_state(State.WALL_STAGGER)

func _die() -> void:
	_stance.end_step(sprite,217)
	_is_dead = true
	state = State.DEAD
	attack_area.set_deferred("monitoring", false)
	charge_area.set_deferred("monitoring", false)
	if _telegraph != null:
		_telegraph.hide_warning()
	if sprite != null:
		sprite.texture = BASE
		sprite.frame = FRAME_DEAD
	GameManager.gain_exp(exp_reward)
	var gold_amount: int = randi_range(gold_min, gold_max)
	GameManager.drop_gold(gold_amount, get_parent(), global_position)
	GameManager.on_enemy_killed()
	var tween: Tween = create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.6)
	tween.tween_callback(queue_free)

func _on_detect_area_body_entered(body: Node) -> void:
	if body.is_in_group("player") and _can_notice(body):
		_player = body
		if state == State.PATROL:
			_change_state(State.CHASE)

func _on_detect_area_body_exited(body: Node) -> void:
	if body == _player:
		_player = null
		if state == State.CHASE:
			_change_state(State.PATROL)

func _on_attack_area_body_entered(body: Node) -> void:
	if state == State.SWIPE and not _attack_hit_done and body.has_method("take_damage") \
			and _is_body_in_front(body, melee_range + 12.0, 58.0):
		_attack_hit_done = true
		body.take_damage(swipe_damage, global_position, "铠甲冰熊爪击")

func _on_charge_area_body_entered(body: Node) -> void:
	if state == State.CHARGING and not _attack_hit_done and body.has_method("take_damage") \
			and _is_body_in_front(body, charge_range_max, 64.0):
		_attack_hit_done = true
		body.take_damage(charge_damage, global_position, "铠甲冰熊冲撞", RiderImpact.HEAVY)

func _is_body_in_front(body: Node, max_x: float, max_y: float) -> bool:
	if not (body is Node2D):
		return false
	var offset := _trail_offset(body)
	if absf(offset.x) > max_x or absf(offset.y) > max_y:
		return false
	return (absf(offset.x) <= 8.0 or sign(offset.x) == _facing_dir) and _clear_lane(body)

func _trail_angle() -> float:
	return Vector2.UP.angle_to(get_floor_normal()) if is_on_floor() else 0.0

func _trail_offset(body: Node2D) -> Vector2:
	return (body.global_position - global_position).rotated(-_trail_angle())

func _clear_lane(body: Node2D) -> bool:
	return _COMBAT_RULES.share_lane(self, body)
