extends CharacterBody2D
# Boss 2 — 冻结守卫
# 防御型：正面护盾减伤，旋转斩 + 跳砸，死亡掉落「雪镜二级」

const _PLACEHOLDER_VISUALS := preload("res://scripts/systems/BossPlaceholderVisuals.gd")
const _BOSS_ATTACK_TELEGRAPH := preload("res://scripts/systems/BossAttackTelegraph.gd")
const _BOSS_REWARD_PICKUP_SCENE := preload("res://scenes/systems/BossRewardPickup.tscn")
const _COMBAT_RULES := preload("res://scripts/systems/EnemyCombatRules.gd")
const _ANIMATION_TIMELINE := preload("res://scripts/systems/EnemyAnimationTimeline.gd")
const _GENERATED_SHEET_PATH := "res://assets/generated/animation/wind_warden.webp"
const POSES := preload("res://scripts/systems/KeeperPoses.gd")
const Pivot := preload("res://scripts/effects/VaultPivot.gd")
const _GENERATED_SPRITE_SCALE := Vector2(0.67, 0.67)

signal defeated

# ── Stats ──────────────────────────────────────────────────
@export var max_hp: int = 1030
@export var march_damage: int = 16
@export var spin_damage: int = 38
@export var slam_damage: int = 50
@export var march_speed: float = 82.0
@export var gravity: float = 980.0
@export var detect_range: float = 500.0
@export var spin_range: float = 300.0
@export var slam_range: float = 240.0
@export var spin_cooldown: float = 3.8
@export var slam_cooldown: float = 5.3
@export var exp_reward: int = 380
@export var shield_bash_damage: int = 35
@export var shield_bash_speed: float = 210.0
@export var shield_bash_cooldown: float = 3.6
@export var slam_air_track_speed: float = 132.0
@export var slam_air_accel: float = 420.0
@export var arena_min_x: float = 0.0
@export var arena_max_x: float = 0.0

var hp: int = max_hp
var _is_dead: bool = false
var _shield_broken: bool = false
var _phase2: bool = false
var _spin_from := 0.0
var _spin_to := 0.0
var _slam_mark := Vector2.ZERO
var _spin_timer: float = 2.0    # 初始冷却，防止开场立刻旋转
var _slam_timer: float = 4.0
var _state_timer: float = 0.0
var _facing: float = 1.0
var _bash_timer: float = 2.6
var _using_generated_sheet: bool = false
var _attack_hit_done := false
var _recovery_duration := 0.60
var _last_attack := ""
var _attack_cycle := 0
var _combat_grace_timer: float = 1.0
var _narrative_intro_active: bool = false

enum State {
	MARCH,
	SPIN_WINDUP, SPINNING,
	SLAM_WINDUP, SLAM_AIR, SLAM_LAND,
	BASH_WINDUP, BASHING,
	RECOVERY, STAGGER, HURT, DEAD
}
var state: State = State.MARCH

@onready var sprite: Sprite2D = $Sprite2D
@onready var _pivot := Pivot.new(Pivot.Kind.WARDEN)
@onready var shield_sprite: Sprite2D = $ShieldSprite
@onready var march_area: Area2D = $MarchArea
@onready var spin_area: Area2D = $SpinArea
@onready var slam_area: Area2D = $SlamArea
@onready var detect_area: Area2D = $DetectArea
@onready var detect_collision: CollisionShape2D = $DetectArea/DetectCollision

var _player: CharacterBody2D = null
var _telegraph: Node = null

func _ready() -> void:
	add_to_group("enemy")
	hp = max_hp
	_ensure_placeholder_visuals()
	_apply_generated_sprite_sheet()
	sprite.add_child(_pivot)
	preload("res://scripts/effects/EnemyLivery.gd").apply(self)
	preload("res://scripts/systems/KeeperContact.gd").install(self, Vector2(52, 109), 24)
	_telegraph = _BOSS_ATTACK_TELEGRAPH.new()
	add_child(_telegraph)
	march_area.monitoring = false
	spin_area.monitoring = false
	slam_area.monitoring = false
	# 敌人体在 layer 3
	set_collision_layer_value(1, false)
	set_collision_layer_value(3, true)
	march_area.set_collision_mask_value(1, false)
	march_area.set_collision_mask_value(2, true)
	spin_area.set_collision_mask_value(1, false)
	spin_area.set_collision_mask_value(2, true)
	slam_area.set_collision_mask_value(1, false)
	slam_area.set_collision_mask_value(2, true)
	detect_area.set_collision_mask_value(1, false)
	detect_area.set_collision_mask_value(2, true)
	_apply_detect_range()
	_set_facing(1.0)

func _ensure_placeholder_visuals() -> void:
	if sprite != null and sprite.texture == null:
		sprite.texture = _PLACEHOLDER_VISUALS.make_frozen_guard_body()
	if shield_sprite != null and shield_sprite.texture == null:
		shield_sprite.texture = _PLACEHOLDER_VISUALS.make_frozen_guard_shield()

func _apply_generated_sprite_sheet() -> void:
	if sprite == null:
		return
	var texture := load(_GENERATED_SHEET_PATH) as Texture2D
	if texture == null:
		return
	sprite.texture = texture
	sprite.hframes = 10
	sprite.vframes = 6
	sprite.frame = 0
	sprite.scale = _GENERATED_SPRITE_SCALE
	_ANIMATION_TIMELINE.align_soles(sprite, $CollisionShape2D, 217.0)
	if shield_sprite != null:
		shield_sprite.visible = false
	_using_generated_sheet = true

var counter_open := false
var _step_frame := 0

func _change_state(new_state: State) -> void:
	_step_frame = sprite.frame if state == State.MARCH and sprite != null else 0
	# A stop leading straight into recovery is one opening, not two.
	const OPENINGS := [State.RECOVERY, State.STAGGER]
	if new_state not in OPENINGS:
		counter_open = false
	elif state not in OPENINGS:
		counter_open = true
	if _telegraph != null and not (state == State.SLAM_WINDUP and new_state == State.SLAM_AIR):
		_telegraph.hide_warning()
	if new_state == State.SLAM_WINDUP:
		var reach := slam_air_track_speed*(1.28 if _phase2 else 1.0)*1160.0/gravity
		var dx := _player.global_position.x-global_position.x if is_instance_valid(_player) else 0.0
		_slam_mark = global_position + Vector2(clampf(dx,-reach,reach),28.0)
		if arena_max_x > arena_min_x:
			_slam_mark.x = clampf(_slam_mark.x,arena_min_x,arena_max_x)
		_set_facing(dx)
	if new_state == State.SPIN_WINDUP:
		_spin_from = global_position.x
		var dx := _player.global_position.x-_spin_from if is_instance_valid(_player) else 0.0
		var reach := 156.0 if _phase2 else 94.0
		_spin_to = _spin_from+clampf(dx,-reach,reach)
		if arena_max_x > arena_min_x:
			_spin_to = clampf(_spin_to,arena_min_x,arena_max_x)
	state = new_state
	_state_timer = 0.0
	if state in [State.HURT,State.DEAD,State.STAGGER]:
		_pivot.turn(sprite,false,217,0.0)
	_update_visual()

func _update_visual() -> void:
	if not _using_generated_sheet or sprite == null:
		return
	match state:
		State.MARCH:
			POSES.play(sprite, [0, 1, 2, 1, 0], _state_timer, 0.60, true)
		State.SPIN_WINDUP:
			POSES.windup(sprite, [0, 3, 4], _state_timer, 0.78, _step_frame)
		State.SPINNING:
			POSES.play(sprite, [4, 5, 6], _state_timer, 0.32)
		State.RECOVERY:
			if _last_attack.is_empty():
				sprite.frame = 0
				return
			# Bring the front boot back under the hips before turning on it.
			var keys := [6,4,3,0] if _last_attack == "spin" else [5,4,3,0]
			if _last_attack == "slam": keys = [9,8,3,0]
			POSES.play(sprite,keys,_state_timer,_recovery_duration-0.17)
		State.SLAM_WINDUP:
			POSES.windup(sprite, [0, 3, 8], _state_timer, 0.68, _step_frame)
		State.SLAM_AIR:
			POSES.play(sprite, [8, 3, 0, 3, 8], _state_timer, 1160.0/gravity)
		State.SLAM_LAND:
			POSES.play(sprite, [8, 9], _state_timer, 0.08)
		State.BASH_WINDUP:
			POSES.windup(sprite, [0, 3, 4], _state_timer, 0.52, _step_frame)
		State.BASHING:
			POSES.play(sprite, [4, 5], _state_timer, 0.34)
		State.STAGGER, State.HURT:
			sprite.frame = 10
		State.DEAD:
			sprite.frame = 11
		_:
			sprite.frame = 0

func play_narrative_intro_pose() -> void:
	if _is_dead or _narrative_intro_active:
		return
	_narrative_intro_active = true
	march_area.monitoring = false
	spin_area.monitoring = false
	slam_area.monitoring = false
	velocity.x = 0.0
	_set_facing(_player.global_position.x - global_position.x if is_instance_valid(_player) else -1.0)
	_change_state(State.BASH_WINDUP)
	if _using_generated_sheet:
		var brace := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		brace.tween_method(_set_shield_brace, 0.0, 1.0, 0.42)
		await brace.finished
		_spawn_narrative_gate_seal()
		var settle := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		settle.tween_method(_set_shield_brace, 1.0, 0.0, 0.34)
		await settle.finished
	_combat_grace_timer = maxf(_combat_grace_timer, 1.35)
	_recovery_duration = 0.75
	_narrative_intro_active = false
	_change_state(State.RECOVERY)
	counter_open = false

func _set_shield_brace(t: float) -> void:
	POSES.play(sprite, [0,3,4,5], t, 1.0)

func _spawn_narrative_gate_seal() -> void:
	const Imprint := preload("res://scripts/effects/KeeperImprint.gd")
	Imprint.place(self, Imprint.Kind.LOCK, Vector2(76.0*_facing,-12))

func _set_facing(dir: float) -> void:
	if is_zero_approx(dir):
		return
	_facing = signf(dir)
	if sprite != null:
		sprite.flip_h = _facing < 0.0
	if shield_sprite != null:
		shield_sprite.position.x = 28.0 * _facing
		shield_sprite.flip_h = _facing < 0.0
	if march_area != null:
		march_area.position.x = 30.0 * _facing

func _physics_process(delta: float) -> void:
	if _is_dead:
		return

	_state_timer += delta
	_spin_timer = max(_spin_timer - delta, 0.0)
	_slam_timer = max(_slam_timer - delta, 0.0)
	_bash_timer = max(_bash_timer - delta, 0.0)
	_combat_grace_timer = max(_combat_grace_timer - delta, 0.0)

	if not is_on_floor():
		velocity.y += gravity * delta
	if _narrative_intro_active:
		velocity.x = 0.0
		move_and_slide()
		return

	# 二阶段：hp < 40% 护盾破碎，进入狂暴
	if not _phase2 and state != State.SLAM_AIR and float(hp) / float(max_hp) < 0.4:
		_enter_phase2()

	match state:
		State.MARCH:
			_do_march(delta)

		State.SPIN_WINDUP:
			velocity.x = 0.0
			if _telegraph != null:
				var travel := _spin_to-_spin_from
				_telegraph.show_snow_print(Vector2(travel*0.5,27),90+absf(travel)*0.5,_state_timer/0.78)
			if _state_timer >= 0.78:
				spin_area.monitoring = true
				_attack_hit_done = false
				_last_attack = "spin"
				_change_state(State.SPINNING)

		State.SPINNING:
			var target := lerpf(_spin_from,_spin_to,smoothstep(0,0.32,_state_timer))
			velocity.x = (target-global_position.x)/delta
			if _state_timer >= 0.32:
				spin_area.monitoring = false
				_spin_timer = spin_cooldown
				_recovery_duration = 0.65
				_change_state(State.RECOVERY)

		State.SLAM_WINDUP:
			velocity.x = 0.0
			_telegraph.show_snow_print(to_local(_slam_mark),110.0,_state_timer/0.68)
			if _state_timer >= 0.68:
				velocity.x = (_slam_mark.x-global_position.x)*gravity/1160.0
				velocity.y = -580.0
				_change_state(State.SLAM_AIR)

		State.SLAM_AIR:
			if (_slam_mark.x-global_position.x)*velocity.x <= 0.0:
				velocity.x = 0.0
			if _state_timer > 0.1 and is_on_floor():
				slam_area.monitoring = true
				_attack_hit_done = false
				_last_attack = "slam"
				_change_state(State.SLAM_LAND)

		State.SLAM_LAND:
			velocity.x = 0.0
			if _state_timer >= 0.24:
				slam_area.monitoring = false
				_slam_timer = slam_cooldown
				_recovery_duration = 0.65
				_change_state(State.RECOVERY)

		State.BASH_WINDUP:
			velocity.x = 0.0
			if _telegraph != null:
				var reach := 96.0+shield_bash_speed*1.32*0.22
				_telegraph.show_edge(Vector2(0,28),_facing*reach,_state_timer/0.52)
			if _state_timer >= 0.52:
				velocity.x = 0.0
				_attack_hit_done = false
				_last_attack = "bash"
				_change_state(State.BASHING)

		State.BASHING:
			var drive := smoothstep(0,0.08,_state_timer)*(1.0-smoothstep(0.22,0.34,_state_timer))
			velocity.x = _facing * shield_bash_speed * 1.32 * drive
			if _state_timer >= 0.08 and _state_timer <= 0.26:
				_hit_player_in_box(96.0, 44.0, shield_bash_damage, "冻结守卫盾击")
			if _state_timer >= 0.34:
				velocity.x = 0.0
				_bash_timer = shield_bash_cooldown
				_recovery_duration = 0.60
				_change_state(State.RECOVERY)

		State.RECOVERY:
			if is_instance_valid(_player):
				var recover_delta_x := _player.global_position.x - global_position.x
				if _state_timer > _recovery_duration - 0.17 and absf(recover_delta_x) > 12.0:
					_set_facing(recover_delta_x)
				velocity.x = _COMBAT_RULES.get_recovery_velocity(
					velocity.x, recover_delta_x, _state_timer, _recovery_duration,
					132.0, march_speed * 0.78, delta
				)
			else:
				velocity.x = move_toward(velocity.x, 0.0, 520.0 * delta)
			if _state_timer >= _recovery_duration:
				_change_state(State.MARCH)

		State.STAGGER:
			velocity.x = move_toward(velocity.x, 0.0, 400.0 * delta)
			if _state_timer >= (_phase2_stagger_time if _phase2 else 0.5):
				_change_state(State.MARCH)

		State.HURT:
			if _state_timer >= 0.25:
				_change_state(State.MARCH)

	move_and_slide()
	if state in [State.SLAM_WINDUP,State.SLAM_AIR]:
		_telegraph.global_position = _slam_mark
	var hit_arena_edge := _clamp_to_arena()
	if hit_arena_edge:
		if state == State.BASHING:
			_bash_timer = shield_bash_cooldown
			_recovery_duration = 0.60
			_change_state(State.RECOVERY)
		elif state == State.SLAM_AIR:
			velocity.x = 0.0

	# 护盾始终朝前
	if shield_sprite:
		shield_sprite.visible = false if _using_generated_sheet else not _shield_broken
	_update_visual()
	var changing_side := state in [State.MARCH,State.RECOVERY]
	_pivot.turn(sprite,changing_side or (_pivot.visible and _state_timer < 0.14),217,delta)
	var brace := 0.085*smoothstep(0,0.48,_state_timer) if state==State.BASH_WINDUP else 0.0
	var drive := 0.105*sin(PI*clampf(_state_timer/0.34,0,1)) if state==State.BASHING else 0.0
	match state:
		State.HURT, State.STAGGER:
			brace = 0.09 * (1.0 - smoothstep(0.03, 0.23, _state_timer))
			drive = -0.065 * (1.0 - smoothstep(0.0, 0.20, _state_timer))
		State.SPIN_WINDUP:
			brace = 0.095*smoothstep(0.0,0.75,_state_timer)
		State.SPINNING:
			brace = 0.095*(1.0-smoothstep(0,0.12,_state_timer))
			drive = 0.12*sin(PI*clampf(_state_timer/0.32,0,1))
		State.SLAM_WINDUP:
			brace = 0.12*sin(PI*clampf(_state_timer/0.68,0,1))
		State.SLAM_AIR:
			brace = -0.045*sin(PI*clampf(_state_timer*gravity/1160.0,0,1))
			drive = clampf(velocity.y/5600.0,-0.07,0.105)
		State.SLAM_LAND:
			brace = 0.13*(1.0-smoothstep(0,0.24,_state_timer))
	_ANIMATION_TIMELINE.plant_pose(sprite,$CollisionShape2D,217,_GENERATED_SPRITE_SCALE,_facing*(drive-brace),brace,delta)

var _phase2_stagger_time: float = 2.0  # 护盾破碎硬直时间

func _do_march(_delta: float) -> void:
	if _combat_grace_timer > 0.0:
		velocity.x = 0.0
		return
	if not is_instance_valid(_player):
		velocity.x = 0.0
		return

	var dir: float = sign(_player.global_position.x - global_position.x)
	var x_dist: float = absf(_player.global_position.x - global_position.x)
	var y_dist: float = absf(_player.global_position.y - global_position.y)
	_set_facing(dir if not is_zero_approx(dir) else _facing)
	var spd: float = march_speed * (1.2 if _phase2 else 1.0)
	velocity.x = _COMBAT_RULES.get_spacing_velocity(
		_player.global_position.x - global_position.x, 98.0, 176.0,
		spd, spd * 0.68
	)

	# 碰墙时跳跃避免卡死
	if is_on_wall() and is_on_floor():
		velocity.y = -500.0

	march_area.monitoring = false
	var candidates: Array[String] = []
	if _bash_timer <= 0.0 and x_dist >= 84.0 and x_dist <= 188.0 and y_dist <= 84.0:
		candidates.append("bash")
	if _spin_timer <= 0.0 and x_dist <= minf(spin_range,246 if _phase2 else 184) and y_dist <= 96.0:
		candidates.append("spin")
	if _slam_timer <= 0.0 and x_dist <= slam_range and y_dist <= 130.0:
		candidates.append("slam")
	var reply := "slam" if _phase2 and _last_attack == "bash" else ""
	var selected_attack := _COMBAT_RULES.choose_attack(candidates, _last_attack, _attack_cycle, reply)
	if selected_attack.is_empty():
		return
	_attack_cycle += 1
	match selected_attack:
		"bash": _change_state(State.BASH_WINDUP)
		"spin": _change_state(State.SPIN_WINDUP)
		"slam": _change_state(State.SLAM_WINDUP)

func _enter_phase2() -> void:
	spin_area.monitoring = false
	slam_area.monitoring = false
	_phase2 = true
	add_to_group(SoundManager.SECOND_PHASE_GROUP)
	_shield_broken = true
	march_speed = 98.0
	spin_cooldown = 3.8
	slam_cooldown = 5.4
	shield_bash_speed = 240.0
	shield_bash_cooldown = 3.7
	slam_air_track_speed = 156.0
	_spin_timer = minf(_spin_timer, 0.65)
	_slam_timer = minf(_slam_timer, 0.95)
	_bash_timer = minf(_bash_timer, 0.45)
	_change_state(State.STAGGER)  # 护盾破碎，先硬直 2 秒

func _apply_detect_range() -> void:
	if detect_collision != null and detect_collision.shape is CircleShape2D:
		(detect_collision.shape as CircleShape2D).radius = detect_range

func get_phase_attack_set() -> Array[String]:
	return ["bash", "spin", "slam"]

func _clamp_to_arena() -> bool:
	if arena_max_x <= arena_min_x:
		return false
	var clamped_x: float = clampf(global_position.x, arena_min_x, arena_max_x)
	if not is_equal_approx(clamped_x, global_position.x):
		global_position.x = clamped_x
		velocity.x = 0.0
		return true
	return false

func _hit_player_in_box(forward_range: float, half_height: float, damage: int, source_name: String) -> void:
	if _attack_hit_done or not is_instance_valid(_player):
		return
	var offset: Vector2 = _player.global_position - global_position
	if offset.x * _facing < 0.0:
		return
	if absf(offset.x) <= forward_range and absf(offset.y) <= half_height:
		_attack_hit_done = true
		_player.take_damage(damage, global_position, source_name, RiderImpact.HEAVY)

# ── 受击 / 死亡 ─────────────────────────────────────────────
func take_damage(amount: int, hit_pos: Vector2 = Vector2.ZERO) -> void:
	if _is_dead:
		return

	var actual: int = amount

	# 护盾：正面减伤 70%（只在 MARCH 状态且护盾未破碎）
	if not _shield_broken and state == State.MARCH and is_instance_valid(_player):
		var facing_right: bool = not sprite.flip_h
		var hit_from_front: bool = (hit_pos.x > global_position.x and facing_right) \
								or (hit_pos.x < global_position.x and not facing_right)
		if hit_from_front:
			actual = int(amount * 0.3)
	if actual > 0 and counter_open:
		counter_open = false
		GameManager.on_boss_hit()

	hp -= actual
	if hp <= 0:
		_die()
		return

	# 护盾中弹闪白，背刺或破盾后才产生硬直
	if sprite:
		var tween := create_tween()
		tween.tween_property(sprite, "modulate", Color(2, 2, 2), 0.05)
		tween.tween_property(sprite, "modulate", Color(1, 1, 1), 0.1)

	if (_shield_broken or actual == amount) and state == State.MARCH:
		var dir: float = sign(global_position.x - (hit_pos.x if hit_pos != Vector2.ZERO else global_position.x - 1.0))
		velocity.x = dir * 100.0
		_change_state(State.HURT)

func _die() -> void:
	_is_dead = true
	_change_state(State.DEAD)
	march_area.monitoring = false
	spin_area.monitoring = false
	slam_area.monitoring = false
	if _telegraph != null:
		_telegraph.hide_warning()
	GameManager.gain_exp(exp_reward)
	GameManager.award_keeper_gold(150, get_parent(), global_position)
	GameManager.has_goggles_part = true   # 用于升级雪镜二级
	GameManager.set_story_flag("boss2_defeated", true)
	# 进化 #2 → 解锁后空翻（二段跳）+ 提升等级上限至 7
	GameManager.evolve()
	_spawn_boss_reward()
	GameManager.on_enemy_killed()
	defeated.emit()
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.8)
	tween.tween_callback(queue_free)

func _spawn_boss_reward() -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var reward: Area2D = _BOSS_REWARD_PICKUP_SCENE.instantiate()
	reward.reward_kind = 2
	reward.label_text = "雪镜升级零件"
	reward.launch_velocity = Vector2(0.0, -145.0)
	parent_node.add_child(reward)
	reward.global_position = global_position + Vector2(0.0, -14.0)

# ── Area 回调 ───────────────────────────────────────────────
func _on_detect_area_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_player = body

func _on_detect_area_body_exited(body: Node) -> void:
	if body == _player and not _COMBAT_RULES.in_live_court(self, body):
		_player = null

func _on_march_area_body_entered(body: Node) -> void:
	pass

func _on_spin_area_body_entered(body: Node) -> void:
	if state == State.SPINNING and not _attack_hit_done and body.has_method("take_damage"):
		_attack_hit_done = true
		body.take_damage(spin_damage, global_position, "冻结守卫旋斩")

func _on_slam_area_body_entered(body: Node) -> void:
	if state == State.SLAM_LAND and not _attack_hit_done and body.has_method("take_damage"):
		_attack_hit_done = true
		body.take_damage(slam_damage, global_position, "冻结守卫跳砸", RiderImpact.HEAVY)

func take_posture_damage(_amount: int, _hit_pos: Vector2 = Vector2.ZERO) -> void:
	if _is_dead or state in [State.SLAM_AIR, State.STAGGER]:
		return
	march_area.monitoring = false
	spin_area.monitoring = false
	slam_area.monitoring = false
	_change_state(State.STAGGER)
