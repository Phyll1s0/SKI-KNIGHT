extends CharacterBody2D
# Boss 1 — 冰川雪豹
# 高机动性：扑跳冲击 + 近战抓击，死亡掉落「平行式滑雪」技能

signal defeated

const _PLACEHOLDER_VISUALS := preload("res://scripts/systems/BossPlaceholderVisuals.gd")
const _BOSS_ATTACK_TELEGRAPH := preload("res://scripts/systems/BossAttackTelegraph.gd")
const _BOSS_REWARD_PICKUP_SCENE := preload("res://scenes/systems/BossRewardPickup.tscn")
const _COMBAT_RULES := preload("res://scripts/systems/EnemyCombatRules.gd")
const _ANIMATION_TIMELINE := preload("res://scripts/systems/EnemyAnimationTimeline.gd")
const _GENERATED_SHEET_PATH := "res://assets/generated/animation/ice_lynx_timeline_12x320.png"
const _GENERATED_FRAME_COUNT := 12
const _GENERATED_SPRITE_SCALE := Vector2(0.58, 0.58)

# ── Stats ──────────────────────────────────────────────────
@export var max_hp: int = 620
@export var attack_damage: int = 16
@export var pounce_damage: int = 22
@export var move_speed: float = 104.0
@export var pounce_height: float = -440.0  # 初速度（负=向上）
@export var gravity: float = 980.0
@export var detect_range: float = 500.0
@export var melee_range: float = 41.8
@export var pounce_range_min: float = 0.0
@export var pounce_range_max: float = 280.0
@export var pounce_cooldown: float = 4.2
@export var melee_cooldown: float = 2.1
@export var exp_reward: int = 1000
@export var attack_reach: float = 30.8
@export var attack_hitbox_size: Vector2 = Vector2(46.0, 35.2)
@export var arena_half_width: float = 220.0
@export var body_hitbox_size: Vector2 = Vector2(52.0, 42.0)
@export var pounce_hitbox_size: Vector2 = Vector2(68.0, 52.8)
@export var visual_scale: Vector2 = Vector2(1.14, 1.14)
@export var phase2_tint: Color = Color(1.35, 0.55, 0.55, 1.0)
@export var opening_pounce_delay: float = 1.1
@export var phase1_pounce_min_x: float = 118.0
@export var phase2_pounce_cooldown: float = 3.0

var hp: int = max_hp
var _is_dead: bool = false
var _pounce_dir: float = 1.0
var _rush := false
var _travel := 0.0
var _flight_time := 0.0
var _pounce_timer: float = 0.0   # 扑跳冷却
var _melee_timer: float = 0.0    # 爪击冷却
var _state_timer: float = 0.0    # 当前状态已用时间
var _phase2: bool = false
var _attack_hit_done := false
var _recovery_duration := 0.55
var _last_attack := ""
var _attack_cycle := 0
var _facing: float = 1.0
var _home_position: Vector2 = Vector2.ZERO
var _arena_min_x: float = 0.0
var _arena_max_x: float = 0.0
var _combat_grace_timer: float = 1.5  # 进场缓冲时间，防止立即攻击
var _using_generated_sheet: bool = false
var _narrative_intro_active: bool = false

enum State { IDLE, APPROACH, POUNCE_WINDUP, POUNCE_AIR, RECOVER, MELEE_WINDUP, MELEE, HURT, DEAD }
var state: State = State.IDLE

@onready var sprite: Sprite2D = $Sprite2D
@onready var body_collision: CollisionShape2D = $CollisionShape2D
@onready var attack_area: Area2D = $AttackArea
@onready var pounce_area: Area2D = $PounceArea
@onready var detect_area: Area2D = $DetectArea

var _player: CharacterBody2D = null
var _telegraph: Node = null

func _ready() -> void:
	add_to_group("enemy")
	hp = max_hp
	_ensure_placeholder_visuals()
	_apply_generated_sprite_sheet()
	_telegraph = _BOSS_ATTACK_TELEGRAPH.new()
	add_child(_telegraph)
	attack_area.monitoring = false
	pounce_area.monitoring = false
	_home_position = global_position
	_arena_min_x = _home_position.x - arena_half_width
	_arena_max_x = _home_position.x + arena_half_width
	# 敌人体在 layer 3
	set_collision_layer_value(1, false)
	set_collision_layer_value(3, true)
	attack_area.set_collision_mask_value(1, false)
	attack_area.set_collision_mask_value(2, true)
	pounce_area.set_collision_mask_value(1, false)
	pounce_area.set_collision_mask_value(2, true)
	detect_area.set_collision_mask_value(1, false)
	detect_area.set_collision_mask_value(2, true)
	_pounce_timer = maxf(_pounce_timer, opening_pounce_delay)
	_apply_tuning()

func _ensure_placeholder_visuals() -> void:
	if sprite != null and sprite.texture == null:
		sprite.texture = _PLACEHOLDER_VISUALS.make_ice_lynx_body()

func _apply_generated_sprite_sheet() -> void:
	if sprite == null:
		return
	var texture := load(_GENERATED_SHEET_PATH) as Texture2D
	if texture == null:
		return
	sprite.texture = texture
	sprite.hframes = _GENERATED_FRAME_COUNT
	sprite.vframes = 1
	sprite.frame = 0
	_using_generated_sheet = true

func _change_state(new_state: State) -> void:
	if _telegraph != null and _telegraph.visible:
		_telegraph.hide_warning()
	state = new_state
	_state_timer = 0.0
	_update_visual()

func _apply_tuning() -> void:
	if sprite != null:
		sprite.scale = _GENERATED_SPRITE_SCALE if _using_generated_sheet else visual_scale
	var attack_collision: CollisionShape2D = attack_area.get_node_or_null("AttackCollision")
	if attack_collision != null and attack_collision.shape is RectangleShape2D:
		(attack_collision.shape as RectangleShape2D).size = attack_hitbox_size
	if body_collision != null and body_collision.shape is RectangleShape2D:
		(body_collision.shape as RectangleShape2D).size = body_hitbox_size
		if _using_generated_sheet:
			_ANIMATION_TIMELINE.align_soles(sprite, body_collision, 217.0)
	var pounce_collision: CollisionShape2D = pounce_area.get_node_or_null("PounceCollision")
	if pounce_collision != null and pounce_collision.shape is RectangleShape2D:
		(pounce_collision.shape as RectangleShape2D).size = pounce_hitbox_size
	var detect_collision: CollisionShape2D = detect_area.get_node_or_null("DetectCollision")
	if detect_collision != null and detect_collision.shape is CircleShape2D:
		(detect_collision.shape as CircleShape2D).radius = detect_range
	if sprite != null:
		sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_set_facing(1.0)
	_update_visual()

func _update_visual() -> void:
	if not _using_generated_sheet or sprite == null:
		return
	match state:
		State.APPROACH:
			_ANIMATION_TIMELINE.apply(sprite, [0, 1, 2, 3], _state_timer, 0.54, true)
		State.POUNCE_WINDUP:
			_ANIMATION_TIMELINE.apply(sprite, [2,3,8] if _rush else [2,3,4], _state_timer, 0.60 if _rush else 0.68)
		State.POUNCE_AIR:
			_ANIMATION_TIMELINE.apply(sprite, [1,2,3,1,2,3] if _rush else [4,5,5,6], _state_timer, _flight_time)
		State.RECOVER:
			var recover_start := 6 if _last_attack in ["rush","pounce"] else 9
			_ANIMATION_TIMELINE.apply(sprite, [recover_start, 7, 3, 0], _state_timer, _recovery_duration)
		State.MELEE_WINDUP:
			_ANIMATION_TIMELINE.apply(sprite, [3, 8], _state_timer, 0.42)
		State.MELEE:
			_ANIMATION_TIMELINE.apply(sprite, [8, 9], _state_timer, 0.25)
		State.HURT:
			sprite.frame = 10
		State.DEAD:
			sprite.frame = 11
		_:
			sprite.frame = int(floor(_state_timer / 0.18)) % 2

func play_narrative_intro_pose() -> void:
	if _is_dead or _narrative_intro_active:
		return
	_narrative_intro_active = true
	attack_area.monitoring = false
	pounce_area.monitoring = false
	velocity.x = 0.0
	_change_state(State.POUNCE_WINDUP)
	if sprite != null:
		var rest_position := sprite.position
		var rest_scale := sprite.scale
		var crouch := create_tween().set_parallel(true)
		crouch.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		crouch.tween_property(sprite, "position", rest_position + Vector2(0.0, 9.0), 0.34)
		crouch.tween_property(sprite, "scale", Vector2(rest_scale.x * 1.06, rest_scale.y * 0.92), 0.34)
		await crouch.finished
		_spawn_narrative_scratch_marks()
		var settle := create_tween().set_parallel(true)
		settle.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		settle.tween_property(sprite, "position", rest_position, 0.30)
		settle.tween_property(sprite, "scale", rest_scale, 0.30)
		await settle.finished
	_combat_grace_timer = maxf(_combat_grace_timer, 1.25)
	_recovery_duration = 0.70
	_narrative_intro_active = false
	_change_state(State.RECOVER)

func _spawn_narrative_scratch_marks() -> void:
	if has_node("NarrativeScratchMarks"):
		return
	var marks := Node2D.new()
	marks.name = "NarrativeScratchMarks"
	marks.position = Vector2(30.0 * _facing, 26.0)
	marks.z_index = -1
	add_child(marks)
	for index in range(3):
		var scratch := Line2D.new()
		scratch.width = 2.5
		scratch.default_color = Color(0.44, 0.76, 1.0, 0.78)
		scratch.points = PackedVector2Array([
			Vector2(-20.0, float(index * 7)),
			Vector2(8.0, float(index * 7 - 4)),
			Vector2(34.0, float(index * 7 - 2)),
		])
		marks.add_child(scratch)

func _phase2_threshold_hp() -> int:
	return int(round(float(max_hp) * 0.55))

func _enter_phase2() -> void:
	_phase2 = true
	pounce_cooldown = phase2_pounce_cooldown
	move_speed *= 1.15
	if sprite != null:
		var tween: Tween = create_tween()
		tween.tween_property(sprite, "modulate", phase2_tint, 0.22)
	attack_area.monitoring = false
	pounce_area.monitoring = false
	_combat_grace_timer = 1.0
	_recovery_duration = 1.0
	_change_state(State.RECOVER)

func _get_melee_damage() -> int:
	return attack_damage + (6 if _phase2 else 0)

func _get_pounce_damage() -> int:
	return pounce_damage

func get_phase_attack_set() -> Array[String]:
	return ["melee", "pounce", "rush"]

func _set_facing(dir: float) -> void:
	if is_zero_approx(dir):
		return
	_facing = signf(dir)
	attack_area.position = Vector2(attack_reach * _facing, 0.0)
	if sprite != null:
		sprite.flip_h = _facing < 0.0

func begin_duel(rider: CharacterBody2D) -> void:
	_player = rider
	_combat_grace_timer = 1.65
	_set_facing(rider.global_position.x-global_position.x)
	_change_state(State.APPROACH)

# Commit to a landing before the tell. A sprint stays low; a leap only
# threatens on descent, leaving room to slip underneath.
func _commit_pass(delta_x: float) -> void:
	_pounce_dir = signf(delta_x) if absf(delta_x)>1 else _facing
	_rush = absf(delta_x)>325 or (_phase2 and _last_attack=="pounce")
	var reach := 385.0 if _rush else 320.0
	var distance := clampf(absf(delta_x)+(58 if _rush else 0),95,reach)
	var landing := clampf(global_position.x+_pounce_dir*distance,_arena_min_x,_arena_max_x)
	_travel = absf(landing-global_position.x)
	_flight_time = maxf(0.18,_travel/(720.0 if _phase2 else 635.0)) if _rush else -2*pounce_height/gravity
	_set_facing(_pounce_dir)
	_change_state(State.POUNCE_WINDUP)

func _is_player_inside_arena() -> bool:
	return is_instance_valid(_player) and absf(_player.global_position.y-_home_position.y)<560 and _player.global_position.x >= _arena_min_x-28 and _player.global_position.x <= _arena_max_x+28

func _get_chase_target_x() -> float:
	if _is_player_inside_arena():
		return _player.global_position.x
	return _home_position.x

func _clamp_to_arena() -> bool:
	var clamped_x: float = clampf(global_position.x, _arena_min_x, _arena_max_x)
	if not is_equal_approx(clamped_x, global_position.x):
		global_position.x = clamped_x
		velocity.x = 0.0
		return true
	return false

func _physics_process(delta: float) -> void:
	if _is_dead:
		return

	_state_timer += delta
	_pounce_timer = max(_pounce_timer - delta, 0.0)
	_melee_timer = max(_melee_timer - delta, 0.0)
	_combat_grace_timer = max(_combat_grace_timer - delta, 0.0)

	# 重力
	if not is_on_floor():
		velocity.y += gravity * delta
	if _narrative_intro_active:
		velocity.x = 0.0
		move_and_slide()
		return

	# 二阶段检测
	if not _phase2 and hp <= _phase2_threshold_hp():
		_enter_phase2()


	match state:
		State.IDLE:
			velocity.x = 0.0
			if _is_player_inside_arena():
				_change_state(State.APPROACH)

		State.APPROACH:
			var target_x: float = _get_chase_target_x()
			var delta_x: float = target_x - global_position.x
			var dir: float = signf(delta_x)
			_set_facing(dir if not is_zero_approx(dir) else _facing)
			velocity.x = move_toward(velocity.x,0.0 if absf(delta_x)<=6.0 else dir*move_speed,delta*980)
			var can_engage: bool = _is_player_inside_arena() and _combat_grace_timer <= 0.0
			var dist: float = global_position.distance_to(_player.global_position) if can_engage else INF
			var horiz_dist: float = absf(delta_x) if can_engage else INF
			var can_melee: bool = can_engage and horiz_dist <= melee_range and absf(_player.position.y - position.y) < 48.0 and _melee_timer <= 0.0
			var can_pounce: bool = can_engage \
				and is_on_floor() and horiz_dist > 86.0 \
				and dist >= pounce_range_min \
				and dist <= pounce_range_max \
				and _pounce_timer <= 0.0 \
				and (_phase2 or horiz_dist >= phase1_pounce_min_x)

			# 碰墙时跳跃避免卡死
			if is_on_wall() and is_on_floor():
				velocity.y = -420.0

			var candidates: Array[String] = []
			if can_melee:
				candidates.append("melee")
			if can_pounce:
				candidates.append("pounce")
			var selected_attack := _COMBAT_RULES.choose_attack(candidates, _last_attack, _attack_cycle)
			if not selected_attack.is_empty():
				_attack_cycle += 1
				if selected_attack == "pounce":
					_commit_pass(delta_x)
				else:
					_change_state(State.MELEE_WINDUP)
			elif can_engage and horiz_dist < phase1_pounce_min_x and _melee_timer <= 0.0:
				# Inside the first pounce's minimum range, close for a claw instead of idling.
				velocity.x = dir * move_speed * 0.72
			elif can_engage:
				var pace := _COMBAT_RULES.get_spacing_velocity(delta_x,78,142,move_speed,move_speed*0.7)
				if horiz_dist>300: pace *= 1.55
				velocity.x = move_toward(velocity.x,pace,delta*1350)

		State.POUNCE_WINDUP:
			velocity.x = 0.0
			if _telegraph != null:
				_telegraph.show_forward(_pounce_dir,_travel,"",14 if _rush else -28)
			if _state_timer >= (0.60 if _rush else 0.68):
				velocity.x = _pounce_dir*_travel/_flight_time
				velocity.y = 0.0 if _rush else pounce_height
				pounce_area.monitoring = _rush
				_attack_hit_done = false
				_last_attack = "rush" if _rush else "pounce"
				_change_state(State.POUNCE_AIR)

		State.POUNCE_AIR:
			if not _rush and velocity.y>=0:
				pounce_area.monitoring = true
			if (_rush and _state_timer>=_flight_time) or (not _rush and _state_timer>0.12 and is_on_floor()):
				_finish_pounce()

		State.RECOVER:
			if is_instance_valid(_player):
				var recover_delta_x := _player.global_position.x - global_position.x
				if _state_timer > _recovery_duration*0.55:
					_set_facing(recover_delta_x)
				velocity.x = _COMBAT_RULES.get_recovery_velocity(
					velocity.x, recover_delta_x, _state_timer, _recovery_duration,
					118.0, move_speed * 0.72, delta
				)
			else:
				velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
			if _state_timer >= _recovery_duration:
				_recovery_duration = 0.55
				_change_state(State.APPROACH)

		State.MELEE_WINDUP:
			velocity.x = 0.0
			if _telegraph != null:
				_telegraph.show_forward(_facing, 82.0, "", -20.0)
			if _state_timer >= 0.42:
				attack_area.monitoring = true
				_attack_hit_done = false
				_last_attack = "melee"
				_change_state(State.MELEE)

		State.MELEE:
			velocity.x = 0.0
			if _state_timer >= 0.25:
				attack_area.monitoring = false
				_melee_timer = melee_cooldown
				_recovery_duration = 0.50
				_change_state(State.RECOVER)

		State.HURT:
			if _state_timer >= 0.3:
				_change_state(State.APPROACH)

	move_and_slide()
	var hit_arena_edge := _clamp_to_arena()
	if hit_arena_edge and state == State.POUNCE_AIR:
		pounce_area.monitoring = false
		_finish_pounce()
	_update_visual()

func _finish_pounce() -> void:
	pounce_area.monitoring = false
	velocity.x = 0.0
	_pounce_timer = pounce_cooldown
	_recovery_duration = 0.72 if _phase2 else 1.0
	_change_state(State.RECOVER)

# ── 受击 / 死亡 ─────────────────────────────────────────────
func take_damage(amount: int, hit_pos: Vector2 = Vector2.ZERO) -> void:
	if _is_dead:
		return
	if amount > 0:
		GameManager.on_boss_hit()
	hp -= amount
	if hp <= 0:
		_die()
	else:
		if state not in [State.POUNCE_AIR, State.RECOVER]:
			attack_area.set_deferred("monitoring", false)
			var dir: float = sign(global_position.x - (hit_pos.x if hit_pos != Vector2.ZERO else global_position.x - 1.0))
			velocity.x = dir * 120.0
			_set_facing(-dir)
			_change_state(State.HURT)

func _die() -> void:
	_is_dead = true
	_change_state(State.DEAD)
	attack_area.set_deferred("monitoring", false)
	pounce_area.set_deferred("monitoring", false)
	if _telegraph != null:
		_telegraph.hide_warning()
	GameManager.gain_exp(exp_reward)
	GameManager.drop_gold(100, get_parent(), global_position)
	GameManager.has_suit_fragment = true   # 用于铁匠合成高级雪服
	GameManager.set_story_flag("boss1_defeated", true)
	# 进化 #1 → 解锁平行式滑雪 + 提升等级上限至20
	GameManager.evolve()
	_spawn_boss_rewards()
	GameManager.on_enemy_killed()
	defeated.emit()
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.6)
	tween.tween_callback(queue_free)

func _spawn_boss_rewards() -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var suit_reward: Area2D = _BOSS_REWARD_PICKUP_SCENE.instantiate()
	suit_reward.reward_kind = 1
	suit_reward.label_text = "雪服碎片"
	suit_reward.launch_velocity = Vector2(-85.0, -125.0)
	parent_node.add_child(suit_reward)
	suit_reward.global_position = global_position + Vector2(-20.0, -8.0)

	var skill_reward: Area2D = _BOSS_REWARD_PICKUP_SCENE.instantiate()
	skill_reward.reward_kind = 0
	skill_reward.label_text = "平行式滑雪"
	skill_reward.launch_velocity = Vector2(92.0, -138.0)
	parent_node.add_child(skill_reward)
	skill_reward.global_position = global_position + Vector2(22.0, -12.0)

# ── Area 回调 ───────────────────────────────────────────────
func _on_detect_area_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_player = body
		if state == State.IDLE:
			_change_state(State.APPROACH)

func _on_detect_area_body_exited(body: Node) -> void:
	if body == _player:
		_player = null
		_change_state(State.IDLE)

func _on_attack_area_body_entered(body: Node) -> void:
	if state == State.MELEE and not _attack_hit_done and body.has_method("take_damage"):
		_attack_hit_done = true
		body.take_damage(_get_melee_damage(), global_position, "冰川雪豹抓击")

func _on_pounce_area_body_entered(body: Node) -> void:
	if state == State.POUNCE_AIR and (_rush or velocity.y>=0) and not _attack_hit_done \
			and body.has_method("take_damage"):
		_attack_hit_done = true
		if _rush:
			body.take_damage(_get_melee_damage(),global_position,"冰川雪豹疾走")
		else:
			body.take_damage(_get_pounce_damage(), global_position, "冰川雪豹扑击", RiderImpact.HEAVY)

func take_posture_damage(_amount: int, _hit_pos: Vector2 = Vector2.ZERO) -> void:
	if _is_dead or state == State.POUNCE_AIR:
		return
	attack_area.monitoring = false
	pounce_area.monitoring = false
	_recovery_duration = 0.65
	_change_state(State.RECOVER)
