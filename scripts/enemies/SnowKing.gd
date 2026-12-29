extends CharacterBody2D

const Thaw := preload("res://scripts/effects/KeeperThaw.gd")
# 最终 Boss — 雪山之王
# Phase one commits to two falls of ice. In the whiteout the king can dissolve and change sides.

const _PLACEHOLDER_VISUALS := preload("res://scripts/systems/BossPlaceholderVisuals.gd")
const _BOSS_ATTACK_TELEGRAPH := preload("res://scripts/systems/BossAttackTelegraph.gd")
const _COMBAT_RULES := preload("res://scripts/systems/EnemyCombatRules.gd")
const _ANIMATION_TIMELINE := preload("res://scripts/systems/EnemyAnimationTimeline.gd")
const _GENERATED_SHEET_PATH := "res://assets/generated/animation/rime_crown_motion.webp"
const POSES := preload("res://scripts/systems/KeeperPoses.gd")
const Step := preload("res://scripts/effects/FrostStep.gd")
const Pivot := preload("res://scripts/effects/VaultPivot.gd")
const _GENERATED_FRAME_COUNT := 12
const FROST_TELL := 0.55
const FROST_TIME := 0.74
const CROWN_LIFT := 0.20
const CROWN_AIR := 0.64
const FALL_TIME := 0.52
const FALL_DELAY := 0.29
const RAISE := 0.52
const CROWN_SETTLE := 0.20
const CROWN_TIME := CROWN_LIFT+CROWN_AIR+CROWN_SETTLE
const CROWN_ART := preload("res://scripts/effects/KeeperImprint.gd")
const _RUN_FOOT := Vector2(0,36)
@onready var _run := _BOSS_ATTACK_TELEGRAPH.new()
var _pass_from := Vector2.ZERO
var _pass_to := Vector2.ZERO
const ICE := preload("res://assets/generated/foregrounds/trail_hardware.webp")
const SPIKES := Rect2(6,797,371,122)
var _slam_target := Vector2.ZERO
var _cast_axis := Vector2.RIGHT
const _GENERATED_SPRITE_SCALE := Vector2(1.32, 1.32)

signal defeated

# ── Stats ──────────────────────────────────────────────────
@export var max_hp: int = 1650
@export var charge_damage: int = 41
@export var slam_damage: int = 54
@export var blizzard_damage: int = 14   # 每颗冰球伤害（PhaseII）
@export var wind_damage: int = 16
@export var charge_speed: float = 455.0
@export var move_speed: float = 128.0
@export var gravity: float = 980.0
@export var detect_range: float = 720.0
@export var charge_range: float = 520.0
@export var slam_range: float = 260.0
@export var blizzard_range: float = 400.0
@export var charge_cooldown: float = 4.1
@export var slam_cooldown: float = 3.7
@export var blizzard_cooldown: float = 5.5
@export var exp_reward: int = 920
@export var iceball_scene: PackedScene = preload("res://scenes/enemies/IceBall.tscn")
@export var cleave_damage: int = 39
@export var cleave_cooldown: float = 3.7
@export var wind_cooldown: float = 4.8
@export var arena_min_x: float = 0.0
@export var arena_max_x: float = 0.0
@export var stagger_lockout: float = 0.72

var hp: int = max_hp
var _is_dead: bool = false
var _phase2: bool = false
var _rage_triggered: bool = false
var _charge_dir: float = 1.0
var _backhand_ready := true
var _charge_timer: float = 2.0
var _slam_timer: float = 4.0
var _blizzard_timer: float = 3.0
var _wind_timer: float = 5.0
var _state_timer: float = 0.0
var _facing: float = 1.0
var _cleave_timer: float = 1.8
var _stagger_lockout_timer: float = 0.0
var _posture := 0
var _using_generated_sheet: bool = false
var _attack_hit_done := false
var _cast_fired := false
var _recovery_duration := 0.60
var _last_attack := ""
var _attack_cycle := 0
var _combat_grace_timer: float = 1.2
var _narrative_intro_active: bool = false

enum State { IDLE, ROAM, CHARGE_WINDUP, CHARGING, CHARGE_STOP,
			 SLAM_WINDUP, SLAM_AIR, SLAM_LAND,
			 CLEAVE_WINDUP, CLEAVE, FROST_DRAW, FROST_BREAK,
			 BLIZZARD_CAST, WIND_BURST,
			 RECOVERY, PHASE2_RAGE, HURT, DEAD, CROWN_PASS }
var state: State = State.IDLE

@onready var sprite: Sprite2D = $Sprite2D
@onready var _pivot := Pivot.new(Pivot.Kind.CROWN)
@onready var charge_area: Area2D = $ChargeArea
@onready var slam_area: Area2D = $SlamArea
@onready var wind_area: Area2D = $WindArea
@onready var detect_area: Area2D = $DetectArea
@onready var detect_collision: CollisionShape2D = $DetectArea/DetectCollision
@onready var muzzle: Marker2D = $Muzzle

var _player: CharacterBody2D = null
var _telegraph: Node = null

func _ready() -> void:
	add_to_group("enemy")
	_ensure_placeholder_visuals()
	_apply_generated_sprite_sheet()
	sprite.add_child(_pivot)
	preload("res://scripts/effects/EnemyLivery.gd").apply(self)
	preload("res://scripts/systems/KeeperContact.gd").install(self, Vector2(84, 147), 30)
	_telegraph = _BOSS_ATTACK_TELEGRAPH.new()
	add_child(_telegraph)
	add_child(_run)
	charge_area.monitoring = false
	slam_area.monitoring = false
	wind_area.monitoring = false
	# 敌人体在 layer 3
	set_collision_layer_value(1, false)
	set_collision_layer_value(3, true)
	charge_area.set_collision_mask_value(1, false)
	charge_area.set_collision_mask_value(2, true)
	slam_area.set_collision_mask_value(1, false)
	slam_area.set_collision_mask_value(2, true)
	wind_area.set_collision_mask_value(1, false)
	wind_area.set_collision_mask_value(2, true)
	detect_area.set_collision_mask_value(1, false)
	detect_area.set_collision_mask_value(2, true)
	_apply_detect_range()
	hp = max_hp
	_set_facing(1.0)

func _ensure_placeholder_visuals() -> void:
	if sprite != null and sprite.texture == null:
		sprite.texture = _PLACEHOLDER_VISUALS.make_snow_king_body()

func _apply_generated_sprite_sheet() -> void:
	if sprite == null:
		return
	var texture := load(_GENERATED_SHEET_PATH) as Texture2D
	if texture == null:
		return
	sprite.texture = texture
	sprite.hframes = _GENERATED_FRAME_COUNT
	sprite.vframes = 5
	sprite.frame = 0
	sprite.scale = _GENERATED_SPRITE_SCALE
	_ANIMATION_TIMELINE.align_soles(sprite, $CollisionShape2D, 217.0)
	_using_generated_sheet = true

var counter_open := false
var _reaction := _ANIMATION_TIMELINE.Recoil.new()
var _step_frame := 0
var _frost_from_stop := false

const WIND_START := 0.40
const WIND_END := 0.46

func _wind_live() -> bool:
	return state == State.WIND_BURST and _state_timer >= WIND_START and _state_timer < WIND_END

func _change_state(new_state: State) -> void:
	match new_state:
		State.CHARGING, State.CROWN_PASS: SoundManager.play_enemy_action(self, SoundManager.Action.RUSH)
		State.CLEAVE: SoundManager.play_enemy_action(self, SoundManager.Action.SWISH)
		State.PHASE2_RAGE: SoundManager.play_enemy_action(self, SoundManager.Action.HEAVY)
	_step_frame = sprite.frame if state == State.ROAM and sprite != null else 0
	if new_state == State.FROST_DRAW:
		_frost_from_stop = state == State.CHARGE_STOP
	# A stop leading straight into recovery is one opening, not two.
	const OPENINGS := [State.RECOVERY, State.CHARGE_STOP]
	if new_state not in OPENINGS:
		counter_open = false
	elif state not in OPENINGS:
		counter_open = true
	if _telegraph != null:
		_telegraph.hide_warning()
		_telegraph.rotation = 0.0
	if new_state in [State.HURT, State.DEAD, State.IDLE, State.PHASE2_RAGE]:
		for area in [charge_area, slam_area, wind_area]:
			if area.monitoring: area.set_deferred("monitoring",false)
	if new_state not in [State.CHARGE_WINDUP,State.CHARGING]:
		_run.hide_warning()
	if new_state == State.SLAM_WINDUP:
		var reach := slam_range
		var dx := clampf(_player.global_position.x-global_position.x,-reach,reach) if is_instance_valid(_player) else 0.0
		_slam_target = global_position + Vector2(dx,33)
		if arena_max_x > arena_min_x:
			_slam_target.x = clampf(_slam_target.x,arena_min_x,arena_max_x)
		_set_facing(dx)
	if state == State.CROWN_PASS:
		sprite.modulate.a = 1.0
	state = new_state
	_state_timer = 0.0
	if state in [State.IDLE,State.HURT,State.DEAD,State.PHASE2_RAGE]:
		_pivot.turn(sprite,false,217,0.0)
	_update_visual()

func _update_visual() -> void:
	if not _using_generated_sheet or sprite == null:
		return
	var t := _state_timer
	match state:
		State.ROAM:
			POSES.quarter(sprite,"king",[0,1,2,1,0],fposmod(t/0.8,1))
		State.CHARGE_WINDUP:
			POSES.windup(sprite, [0,3,4], t, 0.72, _step_frame, "king")
		State.CHARGING:
			if t < 0.31:
				POSES.quarter(sprite,"king",[4,5],smoothstep(0,0.18,t))
			else:
				POSES.quarter(sprite,"king",[5,4],smoothstep(0.31,1.02,t))
		State.CROWN_PASS:
			var arc := minf(t,CROWN_TIME-t)
			POSES.quarter(sprite,"king",[0,3,6,8,0],clampf(arc/(CROWN_TIME*0.5-0.1),0.0,1.0))
		State.CHARGE_STOP:
			POSES.quarter(sprite,"king",[4,3,0],smoothstep(0,0.33,t))
		State.CLEAVE_WINDUP:
			POSES.windup(sprite, [0,3,6], t, 0.41, _step_frame, "king")
		State.CLEAVE:
			POSES.quarter(sprite,"king",[6,7],smoothstep(0.02,0.15,t))
		State.FROST_DRAW:
			POSES.quarter(sprite,"king",[0,3,6,8] if _frost_from_stop else [7,6,8],smoothstep(0,FROST_TELL,t))
		State.FROST_BREAK:
			POSES.quarter(sprite,"king",[8,9,8],smoothstep(0,0.56,t))
		State.BLIZZARD_CAST,State.WIND_BURST:
			POSES.windup(sprite, [0,3,6,8], t, 0.78 if state==State.BLIZZARD_CAST else 0.40, _step_frame, "king")
		State.PHASE2_RAGE:
			POSES.quarter(sprite,"king",[0,3,6,8,6,3,0],smoothstep(0,1.5,t))
		State.SLAM_WINDUP:
			POSES.windup(sprite, [0,3,6], t, RAISE, _step_frame, "king")
		State.SLAM_AIR:
			# Keep the painted ice eruption off the screen until contact.
			POSES.quarter(sprite,"king",[6,3,6,8],clampf(t/FALL_TIME,0,1))
		State.SLAM_LAND:
			POSES.quarter(sprite, "king", [9,8,9,8], smoothstep(0.045,FALL_DELAY+0.24,t))
		State.RECOVERY:
			if _last_attack.is_empty():
				sprite.frame = 0
				return
			var start := 7
			match _last_attack:
				"slam": start = 8
				"blizzard","wind","frost": start = 8
			POSES.quarter(sprite,"king",[start,3,0],smoothstep(0,_recovery_duration-0.17,t))
		State.HURT:
			sprite.frame = 10
		State.DEAD:
			sprite.frame = 11
		_:
			sprite.frame = 0

func play_narrative_intro_pose() -> void:
	if _is_dead or _narrative_intro_active:
		return
	_narrative_intro_active = true
	charge_area.monitoring = false
	slam_area.monitoring = false
	wind_area.monitoring = false
	velocity.x = 0.0
	_set_facing(_player.global_position.x - global_position.x if is_instance_valid(_player) else -1.0)
	_change_state(State.BLIZZARD_CAST)
	if _using_generated_sheet:
		_crown_entry()
	else:
		_finish_intro()

func _finish_intro() -> void:
	_combat_grace_timer = maxf(_combat_grace_timer, 1.5)
	_recovery_duration = 0.85
	_narrative_intro_active = false
	_change_state(State.RECOVERY)
	counter_open = false

func _crown_entry() -> void:
	var rest_modulate := sprite.modulate
	var reveal := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_parallel(true)
	reveal.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	reveal.tween_method(_raise_crown, 0.0, 1.0, 0.48)
	reveal.tween_property(sprite, "modulate", Color(1.20, 1.30, 1.48, 1.0), 0.48)
	reveal.finished.connect(_settle_intro.bind(rest_modulate))

func _settle_intro(rest_modulate: Color) -> void:
	_spawn_narrative_crown_rift()
	var settle := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_parallel(true)
	settle.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	settle.tween_method(_raise_crown, 1.0, 0.0, 0.42)
	settle.tween_property(sprite, "modulate", rest_modulate, 0.42)
	settle.finished.connect(_finish_intro)

func _raise_crown(t: float) -> void:
	POSES.quarter(sprite,"king",[0,3,6,8],t)

func _spawn_narrative_crown_rift() -> void:
	# Keep the lower ice tips just above the raised helm, not across the visor.
	var crest := _RUN_FOOT + Vector2(13.0 * _facing, -193.0) * _GENERATED_SPRITE_SCALE
	CROWN_ART.place(self, CROWN_ART.Kind.CROWN, crest)

func _set_facing(dir: float) -> void:
	if is_zero_approx(dir):
		return
	_facing = signf(dir)
	if sprite != null:
		sprite.flip_h = _facing < 0.0
	if charge_area != null:
		charge_area.position.x = 62.0 * _facing
	if wind_area != null:
		wind_area.position.x = 92.0 * _facing
	if muzzle != null:
		muzzle.position.x = 60.0 * _facing

func _physics_process(delta: float) -> void:
	if _is_dead:
		return

	_state_timer += delta
	_charge_timer = max(_charge_timer - delta, 0.0)
	_slam_timer = max(_slam_timer - delta, 0.0)
	_blizzard_timer = max(_blizzard_timer - delta, 0.0)
	_wind_timer = max(_wind_timer - delta, 0.0)
	_cleave_timer = max(_cleave_timer - delta, 0.0)
	_stagger_lockout_timer = max(_stagger_lockout_timer - delta, 0.0)
	_combat_grace_timer = max(_combat_grace_timer - delta, 0.0)

	if not is_on_floor():
		velocity.y += gravity * delta
	if _narrative_intro_active:
		velocity.x = 0.0
		move_and_slide()
		return

	# 二阶段触发（50% 血量）
	if not _phase2 and state not in [State.SLAM_AIR,State.SLAM_LAND] and hp <= int(round(float(max_hp) * 0.5)):
		_phase2 = true
		add_to_group(SoundManager.SECOND_PHASE_GROUP)
		if sprite != null:
			sprite.modulate = Color(1.08, 1.16, 1.30, 1.0)
		if not _rage_triggered:
			_rage_triggered = true
			_change_state(State.PHASE2_RAGE)
			return

	match state:
		State.IDLE:
			velocity.x = 0.0
			if _player:
				_change_state(State.ROAM)

		State.ROAM:
			_do_roam(delta)

		State.CHARGE_WINDUP:
			velocity.x = 0.0
			_run.gather(_RUN_FOOT, _state_timer / 0.78)
			if _state_timer >= 0.78:
				_set_facing(_charge_dir)
				charge_area.monitoring = true
				_attack_hit_done = false
				_last_attack = "charge"
				velocity.x = _charge_dir * charge_speed * 0.46
				_change_state(State.CHARGING)

		State.CHARGING:
			var drive := (0.46+0.54*smoothstep(0,0.13,_state_timer))*(1.0-0.83*smoothstep(0.33,1.05,_state_timer))
			velocity.x = _charge_dir*charge_speed*drive
			if _state_timer >= 0.30:
				charge_area.monitoring = false
			# 伤害窗结束后仍继续位移，保持机动但不形成长时间碰撞伤害。
			if is_on_wall() or _state_timer >= 1.05:
				charge_area.monitoring = false
				velocity.x = 0.0
				_charge_timer = charge_cooldown
				_change_state(State.CHARGE_STOP)

		State.CHARGE_STOP:
			_reposition_during_recovery(delta, 0.50, 148.0, move_speed * 0.75)
			if _state_timer >= 0.5:
				# A clean pass leaves a counter window, then a committed backhand.
				if _phase2 and is_instance_valid(_player):
					var gap := _player.global_position - global_position
					if gap.x * _charge_dir < -70.0 and absf(gap.x) <= 358.0 and absf(gap.y) < 132.0:
						# Give the next successful cross a different recovery.
						_backhand_ready = not _backhand_ready
						if not _backhand_ready:
							_set_facing(gap.x)
							_change_state(State.FROST_DRAW)
							return
				_change_state(State.ROAM)

		State.SLAM_WINDUP:
			velocity.x = 0.0
			_telegraph.cast(Vector2(_facing * 28, -160), _state_timer / RAISE)
			if _state_timer >= RAISE:
				_change_state(State.SLAM_AIR)
		State.SLAM_AIR:
			velocity.x = 0.0
			if _state_timer >= FALL_TIME:
				_attack_hit_done = false
				_last_attack = "slam"
				_change_state(State.SLAM_LAND)
				_break_ice(0)
		State.SLAM_LAND:
			velocity.x = 0.0
			if _state_timer >= FALL_DELAY and _state_timer - delta < FALL_DELAY:
				_break_ice(1)
			elif (_state_timer > 0.125 and _state_timer < FALL_DELAY) or _state_timer >= FALL_DELAY+0.125:
				slam_area.monitoring = false
			if _state_timer >= FALL_DELAY+0.30:
				_slam_timer = slam_cooldown
				_recovery_duration = 0.58
				_change_state(State.RECOVERY)

		State.CLEAVE_WINDUP:
			velocity.x = 0.0
			if _telegraph != null:
				_telegraph.gather(_RUN_FOOT, _state_timer / 0.44)
			if _state_timer >= 0.44:
				_attack_hit_done = false
				_last_attack = "cleave"
				_cleave_timer = cleave_cooldown
				_change_state(State.CLEAVE)

		State.CLEAVE:
			velocity.x = 0.0
			if _state_timer>=0.05 and _state_timer<=0.165:
				_hit_player_in_box(_cleave_reach(),52,cleave_damage,"雪王斩")
			if _state_timer >= 0.2:
				if _phase2:
					_change_state(State.FROST_DRAW)
					return
				_recovery_duration = 0.55
				_change_state(State.RECOVERY)

		State.FROST_DRAW:
			velocity.x = 0.0
			if _telegraph != null:
				_telegraph.gather(_RUN_FOOT, _state_timer / FROST_TELL)
			if _state_timer >= FROST_TELL:
				_attack_hit_done = false
				_last_attack = "frost"
				_change_state(State.FROST_BREAK)
				SoundManager.play_enemy_action(self,SoundManager.Action.HEAVY)
		State.FROST_BREAK:
			velocity.x = 0.0
			_frost_contact(delta)
			if _state_timer >= FROST_TIME:
				_recovery_duration = 0.79
				_change_state(State.RECOVERY)
		State.BLIZZARD_CAST:
			velocity.x = 0.0
			if _state_timer <= 0.52 and is_instance_valid(_player):
				_set_facing(_player.global_position.x - global_position.x)
				_cast_axis = muzzle.global_position.direction_to(_player.global_position)
			if _telegraph != null and _state_timer < 0.78:
				_telegraph.cast(muzzle.position, _state_timer / 0.78)
			elif _telegraph != null:
				_telegraph.hide_warning()
				_telegraph.rotation = 0.0
			if _state_timer >= 0.78 and not _cast_fired:
				_cast_fired = true
				_last_attack = "blizzard"
				SoundManager.play_enemy_action(self, SoundManager.Action.FROST)
				_fire_blizzard()
			if _state_timer >= 1.35:
				_blizzard_timer = blizzard_cooldown
				_recovery_duration = 0.70
				_change_state(State.RECOVERY)

		State.WIND_BURST:
			velocity.x = 0.0
			# Leave a committed side to cross behind before the blast arrives.
			if _state_timer <= 0.16 and is_instance_valid(_player):
				_set_facing(_player.global_position.x - global_position.x)
			if _state_timer < 0.4:
				_telegraph.gather(_RUN_FOOT, _state_timer / 0.4)
			else:
				_telegraph.hide_warning()
			if _wind_live() and not wind_area.monitoring:
				SoundManager.play_enemy_action(self, SoundManager.Action.RUSH)
			wind_area.monitoring = _wind_live()
			if _state_timer >= 0.68:
				_wind_timer = wind_cooldown
				_recovery_duration = 0.70
				_change_state(State.RECOVERY)

		State.RECOVERY:
			_reposition_during_recovery(delta, _recovery_duration, 144.0, move_speed * 0.72)
			if _state_timer >= _recovery_duration and not _open_crown_pass():
				_change_state(State.ROAM)

		State.CROWN_PASS:
			_travel_crown_pass(delta)

		State.PHASE2_RAGE:
			# 进入狂暴动画（站立硬直 1.5s，表示愤怒）
			velocity.x = 0.0
			if _state_timer >= 1.5:
				# 加速所有冷却，并回到可行动状态。
				charge_cooldown = 3.2
				slam_cooldown = 3.0
				blizzard_cooldown = 4.1
				wind_cooldown = 4.2
				move_speed = 148.0
				_charge_timer = min(_charge_timer, 0.45)
				_slam_timer = min(_slam_timer, 0.8)
				_blizzard_timer = min(_blizzard_timer, 1.1)
				_change_state(State.ROAM)

		State.HURT:
			if _state_timer >= 0.35:
				_change_state(State.ROAM)

	move_and_slide()
	var hit_arena_edge := _clamp_to_arena()
	if hit_arena_edge:
		if state == State.CHARGING:
			charge_area.monitoring = false
			velocity.x = 0.0
			_charge_timer = charge_cooldown
			_change_state(State.CHARGE_STOP)

	if state == State.CHARGING:
		_run.wake(_RUN_FOOT, _charge_dir, _state_timer / 1.05)
	_update_visual()
	if _using_generated_sheet:
		var lean := 0.0
		var load := 0.0
		match state:
			State.CHARGE_WINDUP, State.CLEAVE_WINDUP, State.SLAM_WINDUP:
				load = 0.075*smoothstep(0,0.40,_state_timer)
				lean = -load
			State.CROWN_PASS:
				var air := _pass_progress()
				load = 0.09*sin(PI*clampf(_state_timer/CROWN_LIFT,0,1)) - 0.055*sin(PI*air)
				load += 0.075*sin(PI*clampf((_state_timer-CROWN_LIFT-CROWN_AIR)/CROWN_SETTLE,0,1))
				lean = _facing*signf(_pass_to.x-_pass_from.x)*0.085*sin(TAU*air)
			State.CHARGING: lean = 0.14*(1.0-smoothstep(0.28,0.97,_state_timer))
			State.SLAM_AIR:
				load = -0.055*sin(PI*clampf(_state_timer/FALL_TIME,0,1))
				lean = clampf(velocity.y/5200.0,-0.09,0.1)
			State.BLIZZARD_CAST, State.WIND_BURST:
				var cast := 0.78 if state==State.BLIZZARD_CAST else 0.4
				load = -0.06*sin(PI*clampf(_state_timer/cast,0,1))
				lean = 0.08*sin(PI*smoothstep(cast-0.06,cast+0.22,_state_timer))
			State.HURT:
				load = 0.06 * (1.0 - smoothstep(0.02, 0.27, _state_timer))
				lean = -2.1 * load
			State.CHARGE_STOP: lean = -0.085*(1.0-smoothstep(0,0.38,_state_timer))
			State.CLEAVE: lean = 0.13*smoothstep(0,0.13,_state_timer)
			State.SLAM_LAND: load = 0.12*(1.0-smoothstep(0,0.28,_state_timer))
		var kick := _reaction.step(delta)
		_ANIMATION_TIMELINE.plant_pose(sprite,$CollisionShape2D,217,_GENERATED_SPRITE_SCALE,
			_facing*lean + kick,load + 0.27 * absf(kick),delta)
	var changing_side := state in [State.ROAM,State.RECOVERY,State.CHARGE_STOP,State.CROWN_PASS]
	_pivot.turn(sprite,changing_side or (_pivot.visible and _state_timer < 0.14),217,delta)
	queue_redraw()

# The moving crest is the only active part. The smaller crystals trailing it fade harmlessly.
func _frost_x(age: float) -> float:
	return lerpf(54.0,358.0,clampf(age/FROST_TIME,0,1))

func _frost_contact(dt: float) -> void:
	if _attack_hit_done or not is_instance_valid(_player): return
	var p := to_local(_player.global_position)
	var x := p.x*_facing
	if x >= _frost_x(_state_timer-dt)-23 and x <= _frost_x(_state_timer)+23 and p.y >= -24 and p.y <= 58:
		_attack_hit_done = true
		_player.take_damage(wind_damage,global_position,"王冠霜潮",RiderImpact.HEAVY)

func _fall_point(index: int) -> Vector2:
	var point := _slam_target
	if index > 0:
		point.x += _facing * 136.0
		if arena_max_x > arena_min_x and (point.x > arena_max_x or point.x < arena_min_x):
			point.x -= _facing * 272.0
	return point

func _falling_ice() -> void:
	var flight := _state_timer + (FALL_TIME if state == State.SLAM_LAND else 0.0)
	var cell := _BOSS_ATTACK_TELEGRAPH.FLAKE.get_size() / Vector2(3, 2)
	for i in 2:
		var t := flight - i * FALL_DELAY
		if t < 0 or t > FALL_TIME + 0.29: continue
		var base := to_local(_fall_point(i))
		if t < FALL_TIME:
			var u := t / FALL_TIME
			var start := Vector2(_facing * 28, -160)
			var point := start.lerp(base, u)
			point.y -= sin(PI*u) * 112.0
			var heading := base - start - Vector2.DOWN * PI * cos(PI*u) * 112
			var key := floori(t*24.0) % 6
			draw_set_transform(point, heading.angle())
			draw_texture_rect_region(_BOSS_ATTACK_TELEGRAPH.FLAKE,Rect2(-37,-24,54,50),
				Rect2(Vector2(key%3,floori(key/3.0))*cell, cell))
		else:
			draw_set_transform(base)
			var ice := 1.0 - smoothstep(0.095,0.29,t-FALL_TIME)
			draw_texture_rect_region(ICE, Rect2(-84,-71*ice,168,72*ice), SPIKES, Color(0.87,1.2,1.3,ice))
	draw_set_transform(Vector2.ZERO)

func _break_ice(index: int) -> void:
	slam_area.position = to_local(_fall_point(index)) + Vector2.UP*25
	slam_area.monitoring = true
	SoundManager.play_enemy_action(self, SoundManager.Action.FROST)

func _draw_frost() -> void:
	for i in range(4,-1,-1):
		var age := _state_timer-i*0.075
		if age < 0: continue
		var size := Vector2(72,41)*(1.0-0.13*i)
		var pos := Vector2(_frost_x(age)-size.x*0.5,37-size.y)
		draw_texture_rect_region(ICE,Rect2(pos,size),SPIKES,Color(1,1.25,1.5,1.0-i*0.21))

func _cleave_reach() -> float:
	return lerpf(62,172,smoothstep(0.05,0.15,_state_timer))

func _draw_cleave(tint: Color) -> void:
	var strength := smoothstep(0.018,0.055,_state_timer)*(1.0-smoothstep(0.155,0.20,_state_timer))
	if strength <= 0.001: return
	# Sweep the leading edge through the same horizontal extent as the hit.
	var reach := _cleave_reach()
	var swing := smoothstep(0.02,0.17,_state_timer)
	var edge := PackedVector2Array()
	var light := PackedColorArray()
	for i in 25:
		var u := i/24.0
		edge.append(Vector2(lerpf(12,reach,u),lerpf(-47,-39+57*swing,u)-23*sin(PI*u)))
		light.append(Color(tint,strength*u))
	draw_polyline_colors(edge,light,2.4,true)
	for i in range(23,0,-1):
		edge.append(edge[i]+Vector2(-5,10)*sin(PI*i/24.0))
		light.append(Color(tint,0))
	draw_polygon(edge,light)

# The storm closes with a change of sides, never with a free strike.
# Commit a safe arc above a grounded rider and leave time to see the next tell.
func _open_crown_pass() -> bool:
	if not _phase2 or _last_attack != "blizzard" or _charge_timer > 0.0 or not is_instance_valid(_player):
		return false
	var gap := _player.global_position - global_position
	if absf(gap.x) >= 200.0 or absf(gap.y) > 120.0 or arena_max_x <= arena_min_x or not is_on_floor():
		return false
	var side := signf(gap.x) if not is_zero_approx(gap.x) else _facing
	_pass_from = global_position
	_pass_to = Vector2(_player.global_position.x+side*350.0,global_position.y)
	if absf(gap.x) < 72.0 or _pass_to.x < arena_min_x or _pass_to.x > arena_max_x:
		_pass_to.x = _player.global_position.x-side*350.0
	_pass_to.x = clampf(_pass_to.x,arena_min_x,arena_max_x)
	if absf(_pass_to.x-_pass_from.x) < 130.0: return false
	velocity = Vector2.ZERO
	_change_state(State.CROWN_PASS)
	return true

func _pass_progress() -> float:
	return clampf((_state_timer-CROWN_LIFT)/CROWN_AIR,0.0,1.0)

func _pass_opacity() -> float:
	if state != State.CROWN_PASS: return 1.0
	return Step.opacity(_pass_progress())

func has_solid_body() -> bool:
	return _pass_opacity() >= 0.55

func _travel_crown_pass(_delta: float) -> void:
	var air := _pass_progress()
	velocity = Vector2.ZERO
	# Both banks are clear in the sealed court. Never sweep the physical core through a rider.
	if air >= 0.5 and not global_position.is_equal_approx(_pass_to):
		global_position = _pass_to
		_set_facing(_pass_from.x-_pass_to.x)
	sprite.modulate.a = _pass_opacity()
	if _state_timer >= CROWN_TIME:
		_change_state(State.ROAM)

func _draw() -> void:
	if _is_dead:
		return
	if state in [State.SLAM_AIR, State.SLAM_LAND]:
		_falling_ice()
	if state == State.CROWN_PASS:
		Step.paint(self,_pass_from,_pass_to,_pass_progress())
	if state == State.CROWN_PASS and _state_timer >= CROWN_LIFT + CROWN_AIR:
		var settle := smoothstep(CROWN_LIFT+CROWN_AIR,CROWN_TIME,_state_timer)
		var bloom := sin(PI * sqrt(settle))
		var crest := _RUN_FOOT
		draw_texture_rect_region(CROWN_ART.ART,Rect2(crest-Vector2(54,54),Vector2(108,60)),
			CROWN_ART.PATCH[CROWN_ART.Kind.CROWN],Color(0.78,0.96,1.0,bloom))
	var gold := Color("#edc38a") if _phase2 else Color("#d4e6dc")
	draw_set_transform(Vector2.ZERO,0,Vector2(_facing,1))
	if state == State.WIND_BURST and _state_timer >= WIND_START:
		var fade := 1.0 - smoothstep(WIND_END, 0.63, _state_timer)
		var box: Rect2 = wind_area.get_node("WindCollision").shape.get_rect()
		box.position += Vector2(absf(wind_area.position.x), wind_area.position.y)
		draw_texture_rect_region(BossAttackTelegraph.POWDER, box, BossAttackTelegraph.SPRAY, Color(0.85,0.96,1,fade))
	elif state == State.FROST_BREAK:
		_draw_frost()
	elif state==State.CLEAVE:
		_draw_cleave(gold)

func _do_roam(delta: float) -> void:
	if _combat_grace_timer > 0.0:
		velocity.x = 0.0
		return
	if not is_instance_valid(_player):
		velocity.x = 0.0
		_change_state(State.IDLE)
		return

	var dist := global_position.distance_to(_player.global_position)
	var dir: float = sign(_player.global_position.x - global_position.x)
	var x_dist: float = absf(_player.global_position.x - global_position.x)
	var y_dist: float = absf(_player.global_position.y - global_position.y)
	_set_facing(dir if not is_zero_approx(dir) else _facing)
	var candidates: Array[String] = []
	if _cleave_timer <= 0.0 and x_dist <= 172.0 and y_dist <= 62.0:
		candidates.append("cleave")
	# Closing the last board-length on landing can still deny the charge.
	var run_up := 144.0 if _phase2 and _last_attack == "blizzard" else 200.0
	if _charge_timer <= 0.0 and x_dist >= run_up and dist <= charge_range and y_dist <= 120.0:
		candidates.append("charge")
	if _phase2:
		if _blizzard_timer <= 0.0 and dist <= blizzard_range:
			candidates.append("blizzard")
		# 风暴冲击是二阶段唯一阶段技，不计入三种基础招式。
		if _wind_timer <= 0.0 and dist < 190.0 and y_dist <= 88.0:
			candidates.append("wind")
	else:
		if _slam_timer <= 0.0 and dist <= slam_range:
			candidates.append("slam")
	var reply := ""
	if _phase2:
		if _last_attack == "blizzard": reply = "charge"
		if _last_attack == "charge": reply = "cleave"
	var selected_attack := _COMBAT_RULES.choose_attack(candidates, _last_attack, _attack_cycle, reply)
	if not selected_attack.is_empty():
		_attack_cycle += 1
		match selected_attack:
			"cleave": _change_state(State.CLEAVE_WINDUP)
			"charge":
				_charge_dir = dir
				_change_state(State.CHARGE_WINDUP)
			"blizzard":
				_cast_fired = false
				_change_state(State.BLIZZARD_CAST)
			"wind":
				_attack_hit_done = false
				_last_attack = "wind"
				_change_state(State.WIND_BURST)
			"slam": _change_state(State.SLAM_WINDUP)
		return

	# 普通走近
	var catchup_multiplier := 1.18 if x_dist > 260.0 else 1.0
	var desired := _COMBAT_RULES.get_spacing_velocity(
		_player.global_position.x - global_position.x, 112.0, 205.0,
		move_speed * catchup_multiplier, move_speed * 0.68
	)
	velocity.x = move_toward(velocity.x,desired,610.0*delta)

func _reposition_during_recovery(delta: float, duration: float, distance: float, speed: float) -> void:
	if not is_instance_valid(_player):
		velocity.x = move_toward(velocity.x, 0.0, 700.0 * delta)
		return
	var delta_x := _player.global_position.x - global_position.x
	if _state_timer > duration - 0.17 and absf(delta_x) > 12.0:
		_set_facing(delta_x)
	velocity.x = _COMBAT_RULES.get_recovery_velocity(
		velocity.x, delta_x, _state_timer, duration, distance, speed, delta
	)

func _apply_detect_range() -> void:
	if detect_collision != null and detect_collision.shape is CircleShape2D:
		(detect_collision.shape as CircleShape2D).radius = detect_range

func get_phase_attack_set() -> Array[String]:
	if _phase2:
		return ["cleave", "charge", "blizzard"]
	return ["cleave", "charge", "slam"]

func get_phase_skill() -> String:
	return "wind" if _phase2 else ""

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


func _blizzard_rays() -> Array[Vector2]:
	const FAN := deg_to_rad(24.0)
	return [_cast_axis.rotated(-FAN),_cast_axis,_cast_axis.rotated(FAN)]

func _fire_blizzard() -> void:
	if not is_instance_valid(_player):
		return
	for rotated_dir in _blizzard_rays():
		var ball: Node2D = iceball_scene.instantiate()
		ball.damage = blizzard_damage
		get_parent().add_child(ball)
		ball.global_position = muzzle.global_position
		ball.init(rotated_dir)
		ball.as_frost_edge(Color("#b9f9ff"))
		ball.reply = RiderImpact.Reply.LIFT

# ── 受击 / 死亡 ─────────────────────────────────────────────
func blade_reply() -> int:
	return RiderImpact.Reply.LIFT


func take_damage(amount: int, hit_pos: Vector2 = Vector2.ZERO) -> bool:
	if _is_dead or not has_solid_body():
		return false
	_reaction.kick(global_position.x - hit_pos.x, 0.097 if counter_open else 0.045)
	var answered := amount > 0 and counter_open
	if answered:
		counter_open = false
		GameManager.on_boss_hit()
	hp -= amount
	if hp <= 0:
		_die()
		return answered
	if sprite:
		var tween := create_tween()
		tween.tween_property(sprite, "modulate", Color(2, 2, 2), 0.05)
		var target_color := Color(1.08, 1.16, 1.30, 1.0) if _phase2 else Color(1, 1, 1)
		tween.tween_property(sprite, "modulate", target_color, 0.12)
	if _should_stagger_from_hit():
		var dir: float = sign(global_position.x - (hit_pos.x if hit_pos != Vector2.ZERO else global_position.x - 1.0))
		velocity.x = dir * 80.0
		_stagger_lockout_timer = stagger_lockout * (0.72 if _phase2 else 1.0)
		_change_state(State.HURT)
	return answered

func _should_stagger_from_hit() -> bool:
	if _stagger_lockout_timer > 0.0:
		return false
	if state != State.IDLE and state != State.ROAM:
		return false
	return true

func _die() -> void:
	if _is_dead: return
	_is_dead = true
	Thaw.release(self, Thaw.Keeper.CROWN)
	_change_state(State.DEAD)
	queue_redraw()
	if not GameManager.has_story_flag("final_boss_defeated"):
		GameManager.set_story_flag("final_boss_defeated", true)
		GameManager.gain_exp(exp_reward)
		GameManager.award_keeper_gold(110, get_parent(), global_position)
		GameManager.on_enemy_killed()
	defeated.emit()
	create_tween().tween_callback(queue_free).set_delay(1.2)

# ── Area 回调 ───────────────────────────────────────────────
func _on_detect_area_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_player = body
		if state == State.IDLE:
			_change_state(State.ROAM)

func _on_detect_area_body_exited(body: Node) -> void:
	if _is_dead: return
	if body == _player and not _COMBAT_RULES.in_live_court(self, body):
		_player = null
		_change_state(State.IDLE)

func _on_charge_area_body_entered(body: Node) -> void:
	if state == State.CHARGING and _state_timer <= 0.30 and not _attack_hit_done \
			and body.has_method("take_damage"):
		_attack_hit_done = true
		body.take_damage(charge_damage, global_position, "雪王冲锋", RiderImpact.HEAVY)

func _on_slam_area_body_entered(body: Node) -> void:
	if state == State.SLAM_LAND and not _attack_hit_done and body.has_method("take_damage"):
		_attack_hit_done = true
		body.take_damage(slam_damage, slam_area.global_position, "王冠落霜", RiderImpact.HEAVY)

func _on_wind_area_body_entered(body: Node) -> void:
	if _wind_live() and not _attack_hit_done and body.has_method("take_damage"):
		_attack_hit_done = true
		body.take_damage(wind_damage, global_position, "雪王风暴冲击", RiderImpact.HEAVY)

func take_posture_damage(amount: int, hit_pos: Vector2 = Vector2.ZERO) -> bool:
	if _is_dead or _narrative_intro_active or amount <= 0 or _stagger_lockout_timer > 0.0:
		return false
	if state in [State.SLAM_AIR, State.PHASE2_RAGE, State.RECOVERY, State.CHARGE_STOP, State.HURT]:
		return false
	# Breaking the cast is possible before departure and after reassembly.
	if state == State.CROWN_PASS and _pass_progress() > 0.0 and _pass_progress() < 1.0:
		return false
	_posture += amount
	if _posture < 30:
		return false
	_posture = 0
	var dir: float = sign(global_position.x - (hit_pos.x if hit_pos != Vector2.ZERO else global_position.x - 1.0))
	velocity.x = dir * 64.0
	_stagger_lockout_timer = maxf(4.0, stagger_lockout)
	_change_state(State.HURT)
	return true
