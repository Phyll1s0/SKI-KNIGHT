extends CharacterBody2D

const Thaw := preload("res://scripts/effects/KeeperThaw.gd")
# Boss 1 — 冰川雪豹
# 高机动性：扑跳冲击 + 近战抓击，死亡掉落「平行式滑雪」技能

signal defeated
signal counter_answered

const _PLACEHOLDER_VISUALS := preload("res://scripts/systems/BossPlaceholderVisuals.gd")
const Windup := preload("res://scripts/systems/BossAttackTelegraph.gd")
const _BOSS_REWARD_PICKUP_SCENE := preload("res://scenes/systems/BossRewardPickup.tscn")
const _COMBAT_RULES := preload("res://scripts/systems/EnemyCombatRules.gd")
const _ANIMATION_TIMELINE := preload("res://scripts/systems/EnemyAnimationTimeline.gd")
const _GENERATED_SHEET_PATH := "res://assets/generated/animation/vault_lynx.webp"
const SOLE := 149.0
const CLAW_TELL := 0.40
const CLAW_SWING := 0.27
const RUSH_TELL := 0.53
const LEAP_TELL := 0.62
const _GENERATED_SPRITE_SCALE := Vector2(1.23, 1.23)

# ── Stats ──────────────────────────────────────────────────
@export var max_hp: int = 620
@export var attack_damage: int = 36
@export var pounce_damage: int = 40
@export var move_speed: float = 104.0
@export var pounce_height: float = -440.0  # 初速度（负=向上）
@export var gravity: float = 980.0
@export var detect_range: float = 500.0
@export var melee_range: float = 87.0
@export var pounce_range_min: float = 0.0
@export var pounce_range_max: float = 280.0
@export var pounce_cooldown: float = 4.2
@export var melee_cooldown: float = 2.1
@export var exp_reward: int = 480
@export var attack_reach: float = 73.0
@export var attack_hitbox_size: Vector2 = Vector2(92.0, 52.0)
@export var arena_half_width: float = 220.0
@export var body_hitbox_size: Vector2 = Vector2(124.0, 106.0)
@export var pounce_hitbox_size: Vector2 = Vector2(115.0, 68.0)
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
var _stride_distance := 0.0
var _plant_frame := 0
var _landing_x := 0.0
var _braking_frame := 0
var _step_origin := 0.0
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

enum State { IDLE, APPROACH, POUNCE_WINDUP, POUNCE_AIR, RECOVER, MELEE_WINDUP, MELEE, HURT, DEAD, BOUND }
var state: State = State.IDLE
var counter_open := false
var _reaction := _ANIMATION_TIMELINE.Recoil.new()
var _flinch_cooldown := 0.0
var _posture := 0
var _break_cooldown := 0.0
var _claws := 0
var _bound_goal := 0.0
var _corner_bound := false
const BOUND_TIME := 0.52
const VAULT_PUSH := 0.15
const VAULT_AIR := 0.76
const VAULT_LAND := VAULT_PUSH + VAULT_AIR
const VAULT_END := VAULT_LAND + 0.22

@onready var sprite: Sprite2D = $Sprite2D
@onready var body_collision: CollisionShape2D = $CollisionShape2D
@onready var attack_area: Area2D = $AttackArea
@onready var pounce_area: Area2D = $PounceArea
@onready var detect_area: Area2D = $DetectArea

var _player: CharacterBody2D = null
var _telegraph: Windup
@onready var _pivot := preload("res://scripts/effects/VaultPivot.gd").new()

func _ready() -> void:
	add_to_group("enemy")
	hp = max_hp
	_ensure_placeholder_visuals()
	_apply_generated_sprite_sheet()
	preload("res://scripts/effects/EnemyLivery.gd").apply(self)
	sprite.add_child(_pivot)
	_telegraph = Windup.new()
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
	preload("res://scripts/systems/KeeperContact.gd").install(self, Vector2(94, 82), 22)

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
	sprite.hframes = 9
	sprite.vframes = 13
	sprite.frame = 0
	_using_generated_sheet = true

func _change_state(new_state: State) -> void:
	match new_state:
		State.POUNCE_AIR: SoundManager.play_enemy_action(self, SoundManager.Action.RUSH if _rush else SoundManager.Action.HEAVY)
		State.MELEE, State.BOUND: SoundManager.play_enemy_action(self, SoundManager.Action.SWISH)
	_plant_frame = sprite.frame if state == State.APPROACH and sprite != null else 0
	if new_state == State.APPROACH and state != new_state:
		_stride_distance = 0.0
	# A miss exposes the keeper. Trading hits still allows ordinary damage.
	counter_open = new_state == State.RECOVER and state in [State.POUNCE_AIR, State.MELEE] and not _attack_hit_done
	if new_state in [State.POUNCE_AIR, State.MELEE]:
		_attack_hit_done = false
	if _telegraph != null:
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
			_ANIMATION_TIMELINE.align_soles(sprite, body_collision, SOLE)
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

func _floor_offset() -> float:
	return body_collision.position.y + body_collision.shape.get_rect().end.y - 1.0

func _pose(first: int, last: int, progress: float) -> int:
	return roundi(lerpf(first,last,clampf(progress,0.0,1.0)))

# The first key lives in the original movement strip; its successors are in the follow-through strip.
func _continue_pose(start: int, first: int, last: int, progress: float) -> int:
	var step := _pose(0,last-first+1,progress)
	return start if step == 0 else first+step-1

func _update_visual(dt := 0.0) -> void:
	if not _using_generated_sheet or sprite == null: return
	var lean := 0.0
	var load := 0.0
	match state:
		State.APPROACH:
			if absf(velocity.x)>14:
				sprite.frame = 1+floori(fposmod(_stride_distance,106.0)*12.0/106.0)
				lean = 0.035 * velocity.x / move_speed
			else:
				sprite.frame = 0
		State.POUNCE_WINDUP:
			var t := _state_timer/(RUSH_TELL if _rush else LEAP_TELL)
			sprite.frame = _continue_pose(0,90,96,smoothstep(0.0,0.90,t)) if _rush else _pose(26,29,t)
			load = 0.07*smoothstep(0,0.85,t)
		State.POUNCE_AIR:
			var t := _state_timer/maxf(_flight_time,0.01)
			if _rush:
				if t < 0.23:
					sprite.frame = _pose(96,100,t/0.23)
				elif t < 0.60:
					sprite.frame = _pose(100,104,(t-0.23)/0.37)
				else:
					sprite.frame = _pose(104,109,smoothstep(0.60,1.0,t))
			elif t < 0.70:
				sprite.frame = _pose(29,35,t/0.70)
			else:
				sprite.frame = _continue_pose(35,75,77,(t-0.70)/0.30)
			lean = -sin(PI*clampf(t,0,1))*0.055*_facing if not _rush else 0.035*_facing
		State.MELEE_WINDUP:
			var coil := smoothstep(0.0, CLAW_TELL, _state_timer)
			sprite.frame = _continue_pose(0,13,16,coil)
			load = 0.085*coil
			lean = -0.065*_facing*coil
		State.MELEE:
			var t := _state_timer/CLAW_SWING
			if t <= 0.52:
				sprite.frame = _pose(16,19,t/0.52)
			else:
				sprite.frame = _continue_pose(19,63,65,(t-0.52)/0.48)
			var spring := smoothstep(0.0,0.36,t)
			load = 0.085*(1.0-spring)
			lean = lerpf(-0.065,0.085,spring)*_facing
		State.RECOVER:
			var t := _state_timer/_recovery_duration
			match _braking_frame:
				65: sprite.frame = _pose(65,74,smoothstep(0.0,0.96,t))
				77:
					# Catch the descent on the front pads before the hind legs settle.
					sprite.frame = _pose(77,80,t/0.17) if t < 0.17 else _pose(80,89,smoothstep(0.17,0.88,t))
				109: sprite.frame = _pose(109,116,smoothstep(0.0,0.84,t))
				_: sprite.frame = 0
			load = 0.075*(1.0-smoothstep(0.04,0.46,t))
		State.BOUND:
			if _corner_bound:
				var air := clampf((_state_timer-VAULT_PUSH)/VAULT_AIR,0.0,1.0)
				if _state_timer < VAULT_PUSH:
					sprite.frame = _pose(26,29,_state_timer/VAULT_PUSH)
				elif air < 0.7:
					sprite.frame = _pose(29,35,air/0.7)
				elif _state_timer < VAULT_LAND:
					sprite.frame = _continue_pose(35,75,77,(air-0.7)/0.3)
				else:
					sprite.frame = _pose(77,89,(_state_timer-VAULT_LAND)/(VAULT_END-VAULT_LAND))
				load = 0.09*maxf(0.0,1.0-minf(absf(_state_timer-VAULT_PUSH),absf(_state_timer-VAULT_LAND))/0.15)
				lean = -sin(TAU*air)*0.10*_facing
			else:
				var t := clampf(_state_timer/BOUND_TIME,0,1)
				sprite.frame = _pose(26,29,t/0.2) if t<0.2 else _pose(29,35,(t-0.2)/0.8)
				load = 0.09*maxf(0.0,1.0-absf(t-0.2)*5.0)
				lean = sin(t*PI)*0.08*_facing
		State.HURT:
			sprite.frame = 61
			load = 0.085 * (1.0 - smoothstep(0.03, 0.23, _state_timer))
			lean = -_facing * load
		State.DEAD: sprite.frame = 62
		_:
			sprite.frame = 0
			load = sin(_state_timer*3.6)*0.012
	if _plant_frame in range(1, 13) and state in [State.POUNCE_WINDUP, State.MELEE_WINDUP]:
		# Both sides of the twelve-frame gait meet a planted paw at the seam.
		var step := floori(_state_timer * 60.0)
		var foot := _plant_frame - step if _plant_frame <= 6 else _plant_frame + step
		if foot >= 1 and foot <= 12:
			sprite.frame = foot
	if dt>0.0:
		var kick := _reaction.step(dt)
		_ANIMATION_TIMELINE.plant_pose(sprite,body_collision,SOLE,_GENERATED_SPRITE_SCALE,
			lean + kick,load + 0.32 * absf(kick),dt)
	var turning := state == State.APPROACH or (state in [State.POUNCE_WINDUP,State.MELEE_WINDUP] and _state_timer < 0.18)
	_pivot.turn(sprite, turning and not _narrative_intro_active, SOLE, dt)

func play_narrative_intro_pose() -> void:
	if _is_dead or _narrative_intro_active:
		return
	_narrative_intro_active = true
	attack_area.monitoring = false
	pounce_area.monitoring = false
	velocity.x = 0.0
	_set_facing(_player.global_position.x - global_position.x if is_instance_valid(_player) else -1.0)
	_change_state(State.POUNCE_WINDUP)
	if _using_generated_sheet:
		_score_entry()
	else:
		_finish_intro()

func _finish_intro() -> void:
	_combat_grace_timer = maxf(_combat_grace_timer, 1.25)
	_recovery_duration = 0.70
	_narrative_intro_active = false
	_change_state(State.RECOVER)

func _score_entry() -> void:
	sprite.frame = 0
	var crouch := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	crouch.tween_method(_score_ice, 0.0, 1.0, 0.34)
	crouch.finished.connect(_settle_intro)

func _settle_intro() -> void:
	_spawn_narrative_scratch_marks()
	var settle := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	settle.tween_method(_score_ice, 1.0, 2.0, 0.30)
	settle.finished.connect(_finish_intro)

func _score_ice(t: float) -> void:
	if t <= 1.0:
		sprite.frame = _continue_pose(0,13,20,t)
	else:
		sprite.frame = _pose(20,25,(t-1.0)/0.9) if t < 1.96 else 0

func _spawn_narrative_scratch_marks() -> void:
	const Imprint := preload("res://scripts/effects/KeeperImprint.gd")
	Imprint.place(self, Imprint.Kind.TRACK, Vector2(32.0*_facing,_floor_offset()+1.0), _facing)

func _phase2_threshold_hp() -> int:
	return int(round(float(max_hp) * 0.55))

func _enter_phase2() -> void:
	Thaw.recognition(self, Thaw.Keeper.LYNX)
	_braking_frame = 0
	_phase2 = true
	add_to_group(SoundManager.SECOND_PHASE_GROUP)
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
	attack_area.position = Vector2(attack_reach * _facing, -6.0)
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
	_claws = 0
	_pounce_dir = signf(delta_x) if absf(delta_x)>1 else _facing
	_rush = absf(delta_x)>325 or (_phase2 and _last_attack=="pounce")
	var reach := 385.0 if _rush else 320.0
	var distance := clampf(absf(delta_x)+(58 if _rush else 0),95,reach)
	_landing_x = clampf(global_position.x+_pounce_dir*distance,_arena_min_x,_arena_max_x)
	_travel = absf(_landing_x-global_position.x)
	_flight_time = maxf(0.18,_travel/(520.0 if _phase2 else 450.0)) if _rush else -2*pounce_height/gravity
	_set_facing(_pounce_dir)
	_change_state(State.POUNCE_WINDUP)

# A short non-damaging bound separates claw pairs. Never turn through
# a rider who crossed behind, or spring backwards against the arena wall.
func _try_bound() -> bool:
	if _claws < 2 or not _is_player_inside_arena() or _pounce_timer > BOUND_TIME:
		return false
	var gap := (_player.global_position.x-global_position.x)*_facing
	if gap < 0 or gap > 126: return false
	_step_origin = global_position.x
	_bound_goal = clampf(_step_origin-158*_facing,_arena_min_x,_arena_max_x)
	# A wall behind the keeper used to pin it in a swipe loop. Only
	# after the full opening, clear the rider and plant facing forward.
	_corner_bound = absf(_step_origin-_bound_goal) < 105.0
	if _corner_bound:
		_bound_goal = clampf(_step_origin+238.0*_facing,_arena_min_x,_arena_max_x)
		if absf(_bound_goal-_step_origin) < gap+92.0: return false
	_claws = 0
	_change_state(State.BOUND)
	return true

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
	_flinch_cooldown = maxf(0.0,_flinch_cooldown-delta)
	_break_cooldown = maxf(0.0, _break_cooldown - delta)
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
	if not _phase2 and hp <= _phase2_threshold_hp() and state in [State.APPROACH,State.HURT,State.IDLE]:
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
			var pace := 0.0 if absf(delta_x)<=6.0 else dir*move_speed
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
				pace = dir * move_speed * 0.82
			elif can_engage:
				pace = _COMBAT_RULES.get_spacing_velocity(delta_x,78,142,move_speed,move_speed*0.7)
				if horiz_dist>300: pace *= 1.55
			velocity.x = move_toward(velocity.x,pace,delta*980.0)

		State.POUNCE_WINDUP:
			velocity.x = move_toward(velocity.x,0.0,delta*1350.0)
			if _telegraph != null:
				_telegraph.gather(Vector2.DOWN * _floor_offset(), _state_timer / (RUSH_TELL if _rush else LEAP_TELL))
			if _state_timer >= (RUSH_TELL if _rush else LEAP_TELL):
				_step_origin = global_position.x
				_travel = absf(_landing_x-_step_origin)
				velocity.x = _pass_velocity(delta,delta) if _rush else (_landing_x-_step_origin)/_flight_time
				velocity.y = 0.0 if _rush else pounce_height
				pounce_area.monitoring = false
				_last_attack = "rush" if _rush else "pounce"
				_change_state(State.POUNCE_AIR)

		State.POUNCE_AIR:
			if _rush:
				var t := _state_timer/_flight_time
				velocity.x = _pass_velocity(_state_timer+delta,delta)
				pounce_area.monitoring = t>=0.15 and t<0.82
			elif velocity.y>=0:
				pounce_area.monitoring = true
			if (_rush and _state_timer>=_flight_time) or (not _rush and _state_timer>0.12 and is_on_floor()):
				_finish_pounce()

		State.RECOVER:
			if is_instance_valid(_player):
				var recover_delta_x := _player.global_position.x - global_position.x
				# No instant mirror or skating backwards while the paws are planted.
				if _braking_frame in [65,77,109]:
					velocity.x = move_toward(velocity.x,0.0,delta*610.0)
				else:
					velocity.x = _COMBAT_RULES.get_recovery_velocity(
						velocity.x, recover_delta_x, _state_timer, _recovery_duration,
						118.0, move_speed * 0.72, delta
					)
			else:
				velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
			if _state_timer >= _recovery_duration:
				if _braking_frame == 65 and _try_bound(): return
				# Commit only on the landing side. Dodging through earns the full opening.
				if _phase2 and _braking_frame in [77,109] and _melee_timer <= 0 and is_instance_valid(_player):
					var gap := _player.global_position-global_position
					if gap.x*_facing > 0 and gap.x*_facing < 82 and absf(gap.y)<45:
						_braking_frame = 0
						_change_state(State.MELEE_WINDUP)
						return
				_recovery_duration = 0.55
				_change_state(State.APPROACH)

		State.MELEE_WINDUP:
			velocity.x = move_toward(velocity.x,0.0,delta*1500.0)
			if _telegraph != null:
				_telegraph.gather(Vector2.DOWN * _floor_offset(), _state_timer / CLAW_TELL, 0.8)
			if _state_timer >= CLAW_TELL:
				_step_origin = global_position.x
				_last_attack = "melee"
				_claws += 1
				_change_state(State.MELEE)

		State.MELEE:
			var t := _state_timer/CLAW_SWING
			var lunge := _step_origin + _facing*22.0*smoothstep(0.0,0.80,t)
			velocity.x = (clampf(lunge,_arena_min_x,_arena_max_x)-global_position.x)/delta
			attack_area.monitoring = t>=0.24 and t<0.80
			if _state_timer >= CLAW_SWING:
				_braking_frame = 65
				attack_area.monitoring = false
				_melee_timer = melee_cooldown
				_recovery_duration = 0.50
				_change_state(State.RECOVER)

		State.BOUND:
			var push := VAULT_PUSH if _corner_bound else BOUND_TIME*0.2
			var land := VAULT_LAND if _corner_bound else BOUND_TIME
			var start := push+0.12 if _corner_bound else push
			var x := lerpf(_step_origin,_bound_goal,smoothstep(start,land,_state_timer))
			velocity.x = (x-global_position.x)/delta
			if _state_timer >= push and _state_timer-delta < push:
				velocity.y = -gravity*(VAULT_AIR*0.5 if _corner_bound else BOUND_TIME*0.39)
			if _state_timer >= (VAULT_END if _corner_bound else BOUND_TIME) and is_on_floor():
				_change_state(State.APPROACH)

		State.HURT:
			if _state_timer >= 0.3:
				_change_state(State.APPROACH)

	var before := global_position.x
	move_and_slide()
	_stride_distance += absf(global_position.x-before)
	var hit_arena_edge := _clamp_to_arena()
	if _rush and state == State.POUNCE_AIR and _telegraph != null:
		_telegraph.wake(Vector2.DOWN * _floor_offset(), _pounce_dir, _state_timer / maxf(_flight_time, 0.01))
	if hit_arena_edge and state == State.POUNCE_AIR:
		pounce_area.monitoring = false
		_finish_pounce()
	_update_visual(delta)

# Integrate the eased charge as a target displacement. Tick rate changes
# neither its endpoint nor the braking distance, and collisions still apply.
func _pass_velocity(elapsed: float, dt: float) -> float:
	var t := clampf(elapsed/_flight_time,0,1)
	var x := lerpf(_step_origin,_landing_x,smoothstep(0,1,t))
	return (x-global_position.x)/dt

func _finish_pounce() -> void:
	_braking_frame = 109 if _rush else 77
	pounce_area.monitoring = false
	velocity.x = clampf(velocity.x,-100.0,100.0)
	_pounce_timer = pounce_cooldown
	_recovery_duration = 0.72 if _phase2 else 1.0
	_change_state(State.RECOVER)

# ── 受击 / 死亡 ─────────────────────────────────────────────
func counter_time_left() -> float:
	return _recovery_duration - _state_timer if counter_open else 0.0

func blade_reply() -> int:
	return RiderImpact.Reply.LOW_CUT


func take_damage(amount: int, hit_pos: Vector2 = Vector2.ZERO) -> bool:
	if _is_dead:
		return false
	_reaction.kick(global_position.x - hit_pos.x, 0.143 if counter_open else 0.078)
	var answered := amount > 0 and counter_open
	if answered:
		counter_open = false
		counter_answered.emit()
		GameManager.on_boss_hit()
		amount = roundi(amount * 1.25)
	hp -= amount
	if hp <= 0:
		_die()
	elif state == State.APPROACH and _flinch_cooldown <= 0.0:
		# Chip hits can check an approach, not erase a telegraphed attack.
		_flinch_cooldown = 2.0
		var dir := signf(global_position.x-hit_pos.x) if hit_pos!=Vector2.ZERO else -_facing
		velocity.x = dir*90.0
		_set_facing(-dir)
		_change_state(State.HURT)
	return answered

func _die() -> void:
	if _is_dead: return
	_is_dead = true
	Thaw.release(self, Thaw.Keeper.LYNX)
	_change_state(State.DEAD)
	attack_area.set_deferred("monitoring", false)
	pounce_area.set_deferred("monitoring", false)
	if _telegraph != null:
		_telegraph.hide_warning()
	GameManager.gain_exp(exp_reward)
	GameManager.award_keeper_gold(33, get_parent(), global_position)
	GameManager.has_suit_fragment = not EquipmentManager.has_unlocked(EquipmentManager.Slot.SUIT)
	GameManager.set_story_flag("boss1_defeated", true)
	# 进化 #1 → 解锁平行式滑雪 + 提升等级上限至 5
	GameManager.evolve()
	_spawn_boss_rewards()
	GameManager.on_enemy_killed()
	defeated.emit()

func _spawn_boss_rewards() -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	for slot in [EquipmentManager.Slot.SUIT, EquipmentManager.Slot.SNOWBOARD]:
		if slot == EquipmentManager.Slot.SUIT and not GameManager.has_suit_fragment:
			continue
		var reward := _BOSS_REWARD_PICKUP_SCENE.instantiate()
		parent_node.add_child(reward)
		reward.launch(slot, global_position + Vector2.UP * 12)

# ── Area 回调 ───────────────────────────────────────────────
func _on_detect_area_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_player = body
		if state == State.IDLE:
			_change_state(State.APPROACH)

func _on_detect_area_body_exited(body: Node) -> void:
	if _is_dead: return
	if body == _player and not _COMBAT_RULES.in_live_court(self, body):
		_player = null
		attack_area.set_deferred("monitoring",false)
		pounce_area.set_deferred("monitoring",false)
		_change_state(State.IDLE)

func _on_attack_area_body_entered(body: Node) -> void:
	if state == State.MELEE and _state_timer>=CLAW_SWING*0.24 and _state_timer<CLAW_SWING*0.80 and not _attack_hit_done and body.has_method("take_damage"):
		_attack_hit_done = true
		body.take_damage(_get_melee_damage(), global_position, "岚爪抓击")

func _on_pounce_area_body_entered(body: Node) -> void:
	if state == State.POUNCE_AIR and ((_rush and _state_timer/_flight_time>=0.15 and _state_timer/_flight_time<0.82) or (not _rush and velocity.y>=0)) and not _attack_hit_done \
			and body.has_method("take_damage"):
		_attack_hit_done = true
		if _rush:
			body.take_damage(_get_melee_damage(),global_position,"岚爪疾走")
		else:
			body.take_damage(_get_pounce_damage(), global_position, "岚爪扑击", RiderImpact.HEAVY)

func take_posture_damage(amount: int, _hit_pos: Vector2 = Vector2.ZERO) -> bool:
	if _is_dead or _narrative_intro_active or amount <= 0 or _break_cooldown > 0.0:
		return false
	if state in [State.POUNCE_AIR, State.BOUND, State.HURT, State.RECOVER]:
		return false
	_posture += amount
	if _posture < 24:
		return false
	_posture = 0
	_break_cooldown = 4.0
	_braking_frame = 0
	attack_area.set_deferred("monitoring",false)
	pounce_area.set_deferred("monitoring",false)
	_recovery_duration = 0.65
	_change_state(State.RECOVER)
	counter_open = false
	return true
