extends CharacterBody2D

signal defeated

const _HIT_EFFECT := preload("res://scenes/effects/HitEffect.tscn")
const _PLACEHOLDER_VISUALS := preload("res://scripts/systems/BossPlaceholderVisuals.gd")
const _STAGE_SCALING := preload("res://scripts/systems/EnemyStageScaling.gd")
const STEP_SHEET := preload("res://assets/generated/animation/ice_cat_run.webp")
const EDGE_SHEET := preload("res://assets/generated/animation/ice_cat_edge.webp")
const EDGE_DRAW := 0.34
const EDGE_SKIM := 0.30
const EDGE_SKID := 0.39
var _edge_range := 0.0
var _edge_next := false
const STEP_SIZE := 0.174
const STEP_FEET := [Vector2(232,351),Vector2(232,351),Vector2(232,349),Vector2(233,346),
	Vector2(233,347),Vector2(232,347),Vector2(231,349),Vector2(231,348)]
const _GENERATED_SHEET_PATH := "res://assets/generated/animation/ice_cat_motion.webp"
const POSES := preload("res://scripts/systems/KeeperPoses.gd")
const WALK := [0, 5, 6, 7, 1]
var _plant := 0
const _ATTACK_TELEGRAPH := preload("res://scripts/systems/BossAttackTelegraph.gd")
const _COMBAT_RULES := preload("res://scripts/systems/EnemyCombatRules.gd")
const _ANIMATION_TIMELINE := preload("res://scripts/systems/EnemyAnimationTimeline.gd")

@export var max_hp: int = 56
@export var slash_damage: int = 10
@export var pounce_damage: int = 14
@export var move_speed: float = 125.0
@export var chase_speed: float = 195.0
@export var pounce_speed: float = 340.0
@export var pounce_height: float = -280.0
@export var gravity: float = 980.0
@export var patrol_range: float = 150.0
@export var detect_range: float = 280.0
@export var melee_range: float = 42.0
@export var pounce_range_min: float = 90.0
@export var pounce_range_max: float = 250.0
@export var pounce_cooldown: float = 1.8
@export var melee_cooldown: float = 0.8
@export var exp_reward: int = 20
@export var gold_min: int = 4
@export var gold_max: int = 6
@export var pounce_windup: float = 0.42
@export var pounce_active: float = 0.24
@export var pounce_recovery: float = 0.55
@export var melee_windup: float = 0.22
@export var melee_active: float = 0.12
@export var melee_recovery: float = 0.38

var hp: int = max_hp
var _patrol_dir: int = 1
var _pounce_timer: float = 0.0
var _melee_timer: float = 0.0
var _state_timer: float = 0.0
var _facing_dir: float = 1.0
var _anim_name: String = ""
var _anim_timer: float = 0.0
var _anim_index: int = 0
var _is_dead: bool = false
var _locked_attack_dir := 1.0
var _attack_hit_done := false
var _recovery_duration := 0.55

enum State { PATROL, CHASE, POUNCE_WINDUP, POUNCE_AIR, MELEE_WINDUP, MELEE, RECOVER, HURT, DEAD, EDGE_DRAW, EDGE_SKIM, EDGE_SKID }
var state: State = State.PATROL

@onready var sprite: Sprite2D = $Sprite2D
@onready var attack_area: Area2D = $AttackArea
@onready var pounce_area: Area2D = $PounceArea
@onready var detect_area: Area2D = $DetectArea

var _player: CharacterBody2D = null
var _telegraph: BossAttackTelegraph = null

const _ANIM_SEQUENCES := {
	"idle": [0],
	"run": [1],
	"windup": [2],
	"pounce": [3],
	"hurt": [4],
	"dead": [4],
}

var _stance := _ANIMATION_TIMELINE.new()

func _ready() -> void:
	floor_snap_length = 5.0
	_apply_stage_scaling()
	add_to_group("enemy")
	_ensure_placeholder_visuals()
	_apply_generated_sprite_sheet()
	_set_facing(1.0)
	attack_area.monitoring = false
	pounce_area.monitoring = false
	set_collision_layer_value(1, false)
	set_collision_layer_value(3, true)
	attack_area.set_collision_mask_value(1, false)
	attack_area.set_collision_mask_value(2, true)
	pounce_area.set_collision_mask_value(1, false)
	pounce_area.set_collision_mask_value(2, true)
	detect_area.set_collision_mask_value(1, false)
	detect_area.set_collision_mask_value(2, true)
	_telegraph = _ATTACK_TELEGRAPH.new()
	_telegraph.boss_audio = false
	add_child(_telegraph)
	_COMBAT_RULES.register_spawn(self)

func _apply_stage_scaling() -> void:
	_STAGE_SCALING.apply(self, [&"slash_damage", &"pounce_damage"])
	hp = max_hp

func _ensure_placeholder_visuals() -> void:
	if sprite != null and sprite.texture == null:
		sprite.texture = _PLACEHOLDER_VISUALS.make_ice_cat_body()

func _apply_generated_sprite_sheet() -> void:
	if sprite == null:
		return
	var texture := load(_GENERATED_SHEET_PATH) as Texture2D
	if texture == null:
		return
	sprite.texture = texture
	sprite.hframes = 5
	sprite.vframes = 4
	sprite.scale = Vector2.ONE * 0.38
	_ANIMATION_TIMELINE.align_soles(sprite, $CollisionShape2D, 140.0)

func _change_state(new_state: State) -> void:
	if sprite.texture == EDGE_SHEET and new_state not in [State.EDGE_SKIM, State.EDGE_SKID]:
		_exit_cut()
	if new_state not in [State.PATROL, State.CHASE]: _stance.end_step(sprite,140)
	if new_state in [State.MELEE_WINDUP,State.POUNCE_WINDUP]:
		_plant = maxi(0, WALK.find(sprite.frame))
	state = new_state
	_state_timer = 0.0

func _physics_process(delta: float) -> void:
	if _is_dead:
		return

	_state_timer += delta
	_pounce_timer = max(_pounce_timer - delta, 0.0)
	_melee_timer = max(_melee_timer - delta, 0.0)

	if not is_instance_valid(_player):
		for node in get_tree().get_nodes_in_group("player"):
			if global_position.distance_to(node.global_position) <= detect_range \
					and _can_hunt(node):
				_player = node
				break

	if not is_on_floor():
		velocity.y += gravity * delta

	match state:
		State.PATROL:
			_do_patrol(delta)
		State.CHASE:
			_do_chase(delta)
		State.EDGE_DRAW:
			var u := clampf(_state_timer/EDGE_DRAW,0,1)
			velocity.x = move_toward(velocity.x,0.0,1340*delta)
			_telegraph.gather(Vector2(0,10),u,0.45)
			if u >= 1:
				_telegraph.hide_warning()
				_change_state(State.EDGE_SKIM)
				_attack_hit_done = false
				SoundManager.play_enemy_action(self, SoundManager.Action.SWISH)
		State.EDGE_SKIM:
			# The launch is fixed at the crouch, even if the rider crosses behind.
			var u := clampf(_state_timer/EDGE_SKIM,0,1)
			var prev := clampf((_state_timer-delta)/EDGE_SKIM,0,1)
			var progress := smoothstep(0,1,u)-smoothstep(0,1,prev)
			velocity.x = _locked_attack_dir*_edge_range*progress/maxf(delta,0.0001)
			var blocked := is_on_wall() or not is_on_floor() or not _COMBAT_RULES.has_footing_ahead(self,int(_locked_attack_dir))
			attack_area.monitoring = not blocked and u > 0.14 and u < 0.84
			if blocked or u >= 1:
				velocity.x = 0
				_pounce_timer = pounce_cooldown
				_melee_timer = melee_cooldown
				_change_state(State.EDGE_SKID)
		State.EDGE_SKID:
			velocity.x = 0
			if _state_timer >= EDGE_SKID:
				_change_state(State.CHASE)
		State.POUNCE_WINDUP:
			if _telegraph != null:
				_telegraph.rotation = _grade()
				_telegraph.gather(Vector2(0, 10), _state_timer / pounce_windup, 0.54)
			velocity.x = 0.0
			if _state_timer >= pounce_windup:
				if _telegraph != null:
					_telegraph.hide_warning()
				velocity.x = _locked_attack_dir * pounce_speed
				velocity.y = pounce_height
				pounce_area.monitoring = true
				_attack_hit_done = false
				_change_state(State.POUNCE_AIR)
				SoundManager.play_enemy_action(self, SoundManager.Action.RUSH)
		State.POUNCE_AIR:
			if _state_timer >= pounce_active:
				pounce_area.monitoring = false
			if _state_timer > 0.12 and is_on_floor():
				pounce_area.monitoring = false
				# Plant the forepaws. Keep a short skid, not a full-speed slide
				# through the recovery and the next turn on a steep bank.
				velocity = Vector2(velocity.x * 0.60, 0.0)
				_pounce_timer = pounce_cooldown
				_recovery_duration = pounce_recovery
				_change_state(State.RECOVER)
		State.MELEE_WINDUP:
			if _telegraph != null:
				_telegraph.rotation = _grade()
				_telegraph.gather(Vector2(0, 10), _state_timer / melee_windup, 0.54)
			velocity.x = 0.0
			if _state_timer >= melee_windup:
				if _telegraph != null:
					_telegraph.hide_warning()
				attack_area.monitoring = true
				_attack_hit_done = false
				_change_state(State.MELEE)
				SoundManager.play_enemy_action(self, SoundManager.Action.SWISH)
		State.MELEE:
			velocity.x = 0.0
			if _state_timer >= melee_active:
				attack_area.monitoring = false
				_melee_timer = melee_cooldown
				_recovery_duration = melee_recovery
				_change_state(State.RECOVER)
		State.RECOVER:
			if is_instance_valid(_player):
				var recover_delta_x := _player.global_position.x - global_position.x
				if _state_timer > _recovery_duration * 0.85 and absf(velocity.x) < 32.0 \
						and _can_hunt(_player):
					_set_facing(recover_delta_x)
				velocity.x = _COMBAT_RULES.get_recovery_velocity(
					velocity.x, recover_delta_x, _state_timer, _recovery_duration,
					72.0, 58.0, delta
				)
			else:
				velocity.x = move_toward(velocity.x, 0.0, 700.0 * delta)
			if _state_timer >= _recovery_duration:
				_change_state(State.CHASE)
		State.HURT:
			velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
			if _state_timer >= 0.2:
				_change_state(State.CHASE)

	if state != State.POUNCE_AIR and not is_zero_approx(velocity.x) and not _COMBAT_RULES.has_footing_ahead(self,int(signf(velocity.x))):
		velocity.x = 0.0
	move_and_slide()
	if state == State.PATROL and velocity.x * _patrol_dir > 12.0:
		_set_facing(velocity.x)
	_stance.walk(self, state in [State.PATROL, State.CHASE], 60.0, delta)
	_update_visual(delta)
	if sprite.hframes == 5 or sprite.texture in [STEP_SHEET,EDGE_SHEET]:
		var load := 0.0
		var lean := 0.0
		if state == State.EDGE_SKIM:
			lean = _locked_attack_dir*0.052*sin(PI*clampf(_state_timer/EDGE_SKIM,0,1))
		elif state in [State.MELEE_WINDUP,State.POUNCE_WINDUP]:
			var windup := pounce_windup if state==State.POUNCE_WINDUP else melee_windup
			load = 0.11*smoothstep(0,windup,_state_timer)
			lean = -_locked_attack_dir*load
		elif state==State.POUNCE_AIR:
			lean = _locked_attack_dir*clampf(velocity.y/1900.0,-0.11,0.13)
		elif state==State.RECOVER:
			load = 0.085*(1.0-smoothstep(0,0.20,_state_timer))
		_stance.sample_ground(self, $CollisionShape2D)
		_stance.plant_on_snow(sprite, $CollisionShape2D, 140, Vector2.ONE * 0.38, lean, load, delta, 0.74)

func _do_patrol(delta: float) -> void:
	_patrol_dir = _COMBAT_RULES.patrol_direction(self, _patrol_dir, patrol_range)
	velocity.x = move_toward(velocity.x, move_speed * _patrol_dir, 390.0 * delta)
	if is_instance_valid(_player) and global_position.distance_to(_player.global_position) <= detect_range \
			and _can_hunt(_player):
		_change_state(State.CHASE)

func _do_chase(delta: float) -> void:
	if not is_instance_valid(_player):
		_change_state(State.PATROL)
		return
	if not _can_hunt(_player):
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
	var offset := (_player.global_position-global_position).rotated(-_grade())
	var x_dist := absf(offset.x)
	var y_dist := absf(offset.y)
	if x_dist <= melee_range and y_dist <= 36.0 and _melee_timer <= 0.0:
		_locked_attack_dir = dir
		_set_facing(dir)
		_change_state(State.MELEE_WINDUP)
		return
	if is_on_floor() and x_dist >= pounce_range_min and dist <= pounce_range_max \
			and y_dist <= 72.0 and _pounce_timer <= 0.0:
		_locked_attack_dir = dir
		_set_facing(dir)
		var speed := _player.velocity.x if _player is CharacterBody2D else 0.0
		if y_dist <= 48.0 and (_edge_next or absf(_grade())>0.16 or dir*speed < -162):
			_edge_range = clampf(x_dist-19.0,66.0,142.0)
			_change_state(State.EDGE_DRAW)
		else:
			_change_state(State.POUNCE_WINDUP)
		_edge_next = not _edge_next
		return
	if _melee_timer > 0.0 and x_dist < 72.0:
		_set_facing(dir)
		var pace := _COMBAT_RULES.get_spacing_velocity(
			_player.global_position.x - global_position.x, 54.0, 72.0,
			chase_speed * 0.35, chase_speed * 0.42
		)
		velocity.x = move_toward(velocity.x, pace, 660.0 * delta)
		return
	if is_on_wall() and is_on_floor() and get_wall_normal().x*dir<0:
		_patrol_dir = -int(dir)
		_player = null
		_change_state(State.PATROL)
		return
	_set_facing(dir)
	velocity.x = move_toward(velocity.x, dir * chase_speed, 620.0 * delta)

func _exit_cut() -> void:
	sprite.frame = 0
	sprite.texture = load(_GENERATED_SHEET_PATH)
	sprite.hframes = 5
	sprite.vframes = 4

func _update_visual(delta: float) -> void:
	match state:
		State.EDGE_DRAW, State.EDGE_SKIM, State.EDGE_SKID:
			if sprite.texture != EDGE_SHEET:
				sprite.frame = 0
				sprite.texture = EDGE_SHEET
				sprite.hframes = 8
				sprite.vframes = 6
			var pose := 16.0 * clampf(_state_timer / EDGE_DRAW, 0, 1)
			if state == State.EDGE_SKIM:
				pose = lerpf(16,33,clampf(_state_timer / EDGE_SKIM,0,1))
			elif state == State.EDGE_SKID:
				pose = lerpf(33,47,clampf(_state_timer / EDGE_SKID,0,1))
			sprite.frame = roundi(pose)
		State.PATROL, State.CHASE:
			if is_zero_approx(velocity.x):
				_stance.end_step(sprite,140)
				sprite.frame = 0
			else:
				var key: int = WALK[roundi(4.0 * (1.0 - absf(2.0 * _stance.stride - 1.0)))]
				_stance.step_pose(sprite, STEP_SHEET, STEP_FEET, STEP_SIZE/0.38, key)
		State.POUNCE_WINDUP, State.MELEE_WINDUP:
			var tell := pounce_windup if state==State.POUNCE_WINDUP else melee_windup
			var paw := 1 if _plant >= 2 else 0
			var settle := absf(paw * 4 - _plant) / 60.0
			if _state_timer < settle:
				sprite.frame = WALK[roundi(lerpf(_plant, paw * 4, _state_timer / settle))]
			else:
				POSES.quarter(sprite, "cat", [paw,2], smoothstep(settle, tell * 0.90, _state_timer))
		State.POUNCE_AIR, State.MELEE:
			var span := pounce_active if state==State.POUNCE_AIR else melee_active
			POSES.quarter(sprite,"cat",[2,3],_state_timer/(span*0.7))
		State.RECOVER:
			POSES.quarter(sprite,"cat",[3,1,0],smoothstep(0,_recovery_duration*0.92,_state_timer))
		State.HURT:
			_play_anim("hurt", delta)
		State.DEAD:
			_play_anim("dead", delta)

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
	_stance.end_step(sprite,140)
	if sprite == null or not _ANIM_SEQUENCES.has(anim_name):
		return
	if sprite.texture == EDGE_SHEET: _exit_cut()
	var frames: Array = _ANIM_SEQUENCES[anim_name]
	if not frames.is_empty():
		sprite.frame = int(frames[0])

func _set_facing(direction: float) -> void:
	if direction == 0.0:
		return
	_facing_dir = sign(direction)
	if sprite != null:
		sprite.flip_h = _facing_dir < 0.0
	if attack_area != null:
		attack_area.position.x = absf(attack_area.position.x) * _facing_dir
	if pounce_area != null:
		pounce_area.position.x = absf(pounce_area.position.x) * _facing_dir

func take_damage(amount: int, hit_pos: Vector2 = Vector2.ZERO) -> void:
	if _is_dead:
		return
	hp -= amount
	var fx := _HIT_EFFECT.instantiate()
	get_parent().add_child(fx)
	fx.strike(global_position, hit_pos)
	if hp <= 0:
		_die()
		return
	var dir: float = sign(global_position.x - (hit_pos.x if hit_pos != Vector2.ZERO else global_position.x - 1.0))
	velocity.x = dir * 160.0
	pounce_area.set_deferred("monitoring", false)
	attack_area.set_deferred("monitoring", false)
	if _telegraph != null:
		_telegraph.hide_warning()
	_snap_anim("hurt")
	if state != State.RECOVER:
		_change_state(State.HURT)

func take_posture_damage(_amount: int, _hit_pos: Vector2 = Vector2.ZERO) -> void:
	if _is_dead or state in [State.POUNCE_AIR, State.RECOVER]:
		return
	attack_area.set_deferred("monitoring", false)
	pounce_area.set_deferred("monitoring", false)
	if _telegraph != null:
		_telegraph.hide_warning()
	_change_state(State.HURT)

func _die() -> void:
	_is_dead = true
	state = State.DEAD
	attack_area.set_deferred("monitoring", false)
	pounce_area.set_deferred("monitoring", false)
	if _telegraph != null:
		_telegraph.hide_warning()
	_snap_anim("dead")
	GameManager.gain_exp(exp_reward)
	var gold_amount: int = randi_range(gold_min, gold_max)
	GameManager.drop_gold(gold_amount, get_parent(), global_position)
	GameManager.on_enemy_killed()
	defeated.emit()
	var tween: Tween = create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.45)
	tween.tween_callback(queue_free)

func _on_detect_area_body_entered(body: Node) -> void:
	if body.is_in_group("player") and _can_hunt(body):
		_player = body
		if state == State.PATROL:
			_change_state(State.CHASE)

func _on_detect_area_body_exited(body: Node) -> void:
	if body == _player:
		_player = null
		if state == State.CHASE:
			_change_state(State.PATROL)

func _on_attack_area_body_entered(body: Node) -> void:
	if state in [State.MELEE, State.EDGE_SKIM] and attack_area.monitoring and not _attack_hit_done and body.has_method("take_damage") \
			and _is_body_in_front(body, melee_range + 10.0, 36.0):
		_attack_hit_done = true
		body.take_damage(slash_damage, global_position, "冰猫贴雪截击" if state==State.EDGE_SKIM else "冰猫撕咬")

func _on_pounce_area_body_entered(body: Node) -> void:
	if state == State.POUNCE_AIR and not _attack_hit_done and _state_timer <= pounce_active \
			and body.has_method("take_damage") and _is_body_in_front(body, pounce_range_max, 42.0):
		_attack_hit_done = true
		body.take_damage(pounce_damage, global_position, "冰猫扑袭")

func _is_body_in_front(body: Node, max_x: float, max_y: float) -> bool:
	if not (body is Node2D):
		return false
	var offset := ((body as Node2D).global_position - global_position).rotated(-_grade())
	if absf(offset.x) > max_x or absf(offset.y) > max_y:
		return false
	return (absf(offset.x) <= 6.0 or sign(offset.x) == _facing_dir) and _clear_lane(body)

func _grade() -> float:
	return Vector2.UP.angle_to(get_floor_normal()) if is_on_floor() else 0.0

# The catch bed and the moraine share a room, but not a pursuit lane.
func _can_hunt(target: Node2D) -> bool:
	return _COMBAT_RULES.can_chase(self, target, patrol_range) and _clear_lane(target)

func _clear_lane(target: Node2D) -> bool:
	return _COMBAT_RULES.share_lane(self, target)
