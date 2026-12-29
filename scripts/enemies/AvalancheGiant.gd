extends CharacterBody2D

const Thaw := preload("res://scripts/effects/KeeperThaw.gd")

const _PLACEHOLDER_VISUALS := preload("res://scripts/systems/BossPlaceholderVisuals.gd")
const _BOSS_ATTACK_TELEGRAPH := preload("res://scripts/systems/BossAttackTelegraph.gd")
const _COMBAT_RULES := preload("res://scripts/systems/EnemyCombatRules.gd")
const _ANIMATION_TIMELINE := preload("res://scripts/systems/EnemyAnimationTimeline.gd")
const _GENERATED_SHEET_PATH := "res://assets/generated/animation/chain_engine.webp"
const STANCE := preload(_GENERATED_SHEET_PATH)
const CAST := preload("res://assets/generated/animation/foundry_cast.webp")
const POSES := preload("res://scripts/systems/KeeperPoses.gd")
const Pivot := preload("res://scripts/effects/VaultPivot.gd")
const _GENERATED_SPRITE_SCALE := Vector2(1.08, 1.08)

signal defeated

@export var max_hp: int = 1490
@export var punch_damage: int = 37
@export var slam_damage: int = 55
@export var avalanche_damage: int = 33
@export var move_speed: float = 114.0
@export var gravity: float = 980.0
@export var detect_range: float = 720.0
@export var melee_range: float = 72.0
@export var slam_range: float = 378.0
@export var avalanche_range: float = 360.0
@export var slam_cooldown: float = 2.18
@export var avalanche_cooldown: float = 2.37
@export var exp_reward: int = 780
@export var gold_reward: int = 80
@export var sweep_damage: int = 33
@export var sweep_cooldown: float = 4.2
@export var rush_damage: int = 40
@export var rush_speed: float = 300.0
@export var rush_range: float = 520.0
@export var rush_cooldown: float = 3.9
@export var quake_damage: int = 26
@export var stagger_lockout: float = 0.75
@export var arena_min_x: float = 0.0
@export var arena_max_x: float = 0.0

var hp: int = max_hp
var _is_dead: bool = false
var _phase2: bool = false
var _slam_timer: float = 2.4
var _avalanche_timer: float = 1.8
var _state_timer: float = 0.0
var _facing: float = 1.0
var _sweep_timer: float = 2.2
var _rush_timer: float = 2.8
var _stagger_lockout_timer: float = 0.0
var _linked := false
var _sweep_connected := false
var _feed_chain := false
var _spent_feed := false
const _FEED_TIME := 0.31
const _LONG_TIP := Vector2(280, 27)
var _rake_start := Vector2.ZERO
var _rake_end := Vector2.ZERO
var _rake_armed := false
const _RAKE_OUT := 0.30
const _RAKE_TIME := 0.77
var _slam_mark := Vector2.ZERO
var _enrage_quake_done: bool = false
var _using_generated_sheet: bool = false
var _attack_hit_done := false
var _recovery_duration := 0.60
var _last_attack := ""
var _attack_cycle := 0
var _empty_reels := 0
var _punch_step := 0.0
var _punch_cooldown := 0.0
var _combat_grace_timer: float = 1.0
var _narrative_intro_active: bool = false
var _stamp: Node2D
const _RUSH_TELL := 0.64
const _RUSH_TIME := 0.66
const _RUSH_ACTIVE := 0.30
const _RUSH_FOOT := Vector2(0,46)
@onready var _run := _BOSS_ATTACK_TELEGRAPH.new()
var _brace_from := 0.0
var _brace_x := 0.0
const _SWEEP_TIME := 0.32
const _TENSION := 0.43
const _REEL := 0.36
const _CHAIN_LIFT := 0.49
const _CHAIN_FLIGHT := 0.41
const _CHAIN_LAND := 0.57
const _SNOW_LIFT := 0.49
const _SNOW_HIT := 0.75
const _SNOW_END := 0.82
const _SNOW_SETTLE := 1.05
const _SNOW_IMPACT := Vector2(70, 25)
const _STAMP_RADIUS := 32.0
const _STAMP_BONUS := 6
const _CAST_TIP := Vector2(-27, -127)
const _DUST := preload("res://scripts/systems/BossAttackTelegraph.gd")
const _HOME_TIP := Vector2(38,24)
const _DRAWN_TIP := Vector2(-38,-65)
const _EXTENDED_TIP := Vector2(171,15)

enum State {
	IDLE, ROAM,
	PUNCH_WINDUP, PUNCH,
	SLAM_WINDUP, SLAM_AIR, SLAM_LAND, RAKE,
	AVALANCHE_CAST,
	SWEEP_WINDUP, SWEEP, TENSION, PAYOUT, REEL,
	RUSH_WINDUP, RUSHING, RUSH_RECOVER,
	RECOVERY, ENRAGE, HURT, DEAD
}
var state: State = State.IDLE

@onready var sprite: Sprite2D = $Sprite2D
@onready var _pivot := Pivot.new(Pivot.Kind.ENGINE)
@onready var punch_area: Area2D = $PunchArea
@onready var slam_area: Area2D = $SlamArea
@onready var avalanche_area: Area2D = $AvalancheArea
@onready var detect_area: Area2D = $DetectArea
@onready var detect_collision: CollisionShape2D = $DetectArea/DetectCollision

var _player: CharacterBody2D = null
var _telegraph: Node = null

func _ready() -> void:
	add_to_group("enemy")
	_ensure_placeholder_visuals()
	_apply_generated_sprite_sheet()
	sprite.add_child(_pivot)
	preload("res://scripts/effects/EnemyLivery.gd").apply(self)
	preload("res://scripts/systems/KeeperContact.gd").install(self, Vector2(116, 162), 29)
	_telegraph = _BOSS_ATTACK_TELEGRAPH.new()
	add_child(_telegraph)
	add_child(_run)
	punch_area.monitoring = false
	slam_area.monitoring = false
	avalanche_area.monitoring = false
	set_collision_layer_value(1, false)
	set_collision_layer_value(3, true)
	punch_area.set_collision_mask_value(1, false)
	punch_area.set_collision_mask_value(2, true)
	slam_area.set_collision_mask_value(1, false)
	slam_area.set_collision_mask_value(2, true)
	avalanche_area.set_collision_mask_value(1, false)
	avalanche_area.set_collision_mask_value(2, true)
	detect_area.set_collision_mask_value(1, false)
	detect_area.set_collision_mask_value(2, true)
	_apply_detect_range()
	hp = max_hp
	_set_facing(1.0)
	_stamp = Node2D.new()
	_stamp.name = "ThirdLockWeight"
	_stamp.z_index = 2
	_stamp.draw.connect(_draw_stamp)
	add_child(_stamp)

func _ensure_placeholder_visuals() -> void:
	if sprite != null and sprite.texture == null:
		sprite.texture = _PLACEHOLDER_VISUALS.make_avalanche_giant_body()

func _apply_generated_sprite_sheet() -> void:
	if sprite == null:
		return
	sprite.texture = STANCE
	sprite.hframes = 10
	sprite.vframes = 6
	sprite.frame = 0
	sprite.scale = _GENERATED_SPRITE_SCALE
	_ANIMATION_TIMELINE.align_soles(sprite, $CollisionShape2D, 217.0)
	_using_generated_sheet = true

var counter_open := false
var _reaction := _ANIMATION_TIMELINE.Recoil.new()
var _step_frame := 0
var _rush_exit := 1.0
var _brake_tip := Vector2(53,22)

func _change_state(new_state: State) -> void:
	if new_state in [State.ROAM, State.HURT, State.DEAD, State.IDLE, State.ENRAGE]:
		_linked = false
	if new_state == State.TENSION:
		_sweep_connected = _attack_hit_done
		_feed_chain = _can_feed_chain()
		_spent_feed = _feed_chain
	elif new_state not in [State.PAYOUT, State.REEL]:
		_feed_chain = false
	if new_state == State.SLAM_LAND:
		_rake_armed = _phase2 and not _linked and _has_runout()
	elif new_state != State.RAKE:
		_rake_armed = false
	if new_state in [State.RUSHING, State.AVALANCHE_CAST]:
		_attack_hit_done = false
	if new_state == State.RUSH_RECOVER:
		# A wall may interrupt the drive before the leading foot comes down.
		_brake_tip = _stamp_tip()
		_rush_exit = _rush_progress()
	_step_frame = sprite.frame if state == State.ROAM and sprite != null else 0
	# A stop leading straight into recovery is one opening, not two.
	const OPENINGS := [State.RECOVERY, State.RUSH_RECOVER]
	if new_state not in OPENINGS:
		counter_open = false
	elif state not in OPENINGS:
		counter_open = true
	if _telegraph != null and _telegraph.visible:
		_telegraph.hide_warning()
	if new_state in [State.HURT, State.DEAD, State.IDLE, State.ENRAGE]:
		# A posture break may come from a contact signal during the physics flush.
		for area in [punch_area, slam_area, avalanche_area]:
			if area.monitoring: area.set_deferred("monitoring",false)
	if new_state == State.RUSH_WINDUP:
		_brace_from = global_position.x
		_brace_x = _brace_from - _facing*32.0
		if arena_max_x > arena_min_x:
			_brace_x = clampf(_brace_x,arena_min_x,arena_max_x)
	elif new_state != State.RUSHING:
		_run.hide_warning()
	state = new_state
	if state == State.PUNCH_WINDUP:
		var gap := absf(_player.global_position.x-global_position.x) if is_instance_valid(_player) else 0.0
		_punch_step = clampf(gap-106.0,0.0,54.0)*_facing
		_brace_from = global_position.x
	if state == State.SLAM_WINDUP:
		var dx := _player.global_position.x-global_position.x if is_instance_valid(_player) else _facing*145
		var side := signf(dx) if not is_zero_approx(dx) else _facing
		_slam_mark = global_position + Vector2(side*clampf(absf(dx), 112, slam_range), _RUSH_FOOT.y)
		if arena_max_x > arena_min_x:
			_slam_mark.x = clampf(_slam_mark.x,arena_min_x,arena_max_x)
		_set_facing(dx)
	_state_timer = 0.0
	if state in [State.IDLE,State.HURT,State.DEAD,State.ENRAGE]:
		_pivot.turn(sprite,false,217,0.0)
	_update_visual()

func _update_visual() -> void:
	if not _using_generated_sheet or sprite == null:
		return
	var casting := state in [State.SLAM_WINDUP,State.SLAM_AIR,State.SLAM_LAND,State.RAKE,State.AVALANCHE_CAST] and not _narrative_intro_active
	var page := CAST if casting else STANCE
	if sprite.texture != page:
		sprite.texture = page
		_ANIMATION_TIMELINE.align_soles(sprite,$CollisionShape2D,_sole())
	match state:
		State.ROAM:
			POSES.play(sprite, [0, 1, 2, 1, 0], _state_timer, 0.64, true)
		State.PUNCH_WINDUP:
			POSES.windup(sprite, [0, 4, 3], _state_timer, 0.40, _step_frame)
		State.PUNCH:
			POSES.play(sprite, [3, 4, 5], _state_timer, 0.18)
		State.SWEEP_WINDUP:
			POSES.windup(sprite, [0, 3, 6], _state_timer, 0.46, _step_frame)
		State.SWEEP:
			POSES.play(sprite, [6, 3, 5], _state_timer, _SWEEP_TIME)
		State.TENSION:
			if _feed_chain:
				POSES.play(sprite, [5,4,3], _state_timer, _TENSION)
			else:
				POSES.play(sprite,[5,4],_state_timer,_TENSION)
		State.PAYOUT:
			POSES.play(sprite, [3,4,5], _state_timer, _FEED_TIME)
		State.REEL:
			POSES.play(sprite, [5,4,3,0] if _feed_chain else [4,3,0], _state_timer, _reel_time())
		State.AVALANCHE_CAST:
			if _state_timer < _SNOW_LIFT:
				sprite.frame = roundi(29 * smoothstep(0, _SNOW_LIFT, _state_timer))
			elif _state_timer < _SNOW_HIT:
				sprite.frame = 29 + roundi(15 * inverse_lerp(_SNOW_LIFT, _SNOW_HIT, _state_timer))
			else:
				sprite.frame = 44 + roundi(15 * smoothstep(_SNOW_END, _SNOW_SETTLE, _state_timer))
		State.RUSH_WINDUP:
			POSES.windup(sprite, [0, 3, 7], _state_timer, _RUSH_TELL, _step_frame)
		State.RUSHING:
			POSES.play(sprite, [7, 3, 4, 5], _rush_progress(), 1.0)
		State.RUSH_RECOVER:
			if _state_timer < 0.09:
				POSES.play(sprite, [7, 3, 4, 5], lerpf(_rush_exit, 1.0, smoothstep(0, 0.09, _state_timer)), 1.0)
			else:
				POSES.play(sprite, [5, 4, 3, 0], _state_timer - 0.09, 0.44)
		State.SLAM_WINDUP:
			sprite.frame = roundi(29*smoothstep(0,_CHAIN_LIFT,_state_timer))
		State.SLAM_AIR:
			sprite.frame = 29+roundi(15*clampf(_state_timer/_CHAIN_FLIGHT,0,1))
		State.SLAM_LAND:
			if casting:
				var frames := 3 if _rake_armed else 15
				sprite.frame = 44 + roundi(frames * smoothstep(0.08, _CHAIN_LAND, _state_timer))
		State.RAKE:
			# Lean into the extra length before the elbow takes the load back.
			if _state_timer < _RAKE_OUT:
				sprite.frame = 47 - roundi(4 * smoothstep(0.0, _RAKE_OUT, _state_timer))
			else:
				sprite.frame = 43 + roundi(16 * smoothstep(_RAKE_OUT, _RAKE_TIME, _state_timer))
		State.RECOVERY:
			if _last_attack.is_empty():
				sprite.frame = 0
				return
			var recover_start := 5
			match _last_attack:
				"slam": recover_start = 0
				"rush": recover_start = 7
				"sweep": recover_start = 5
				"reel": recover_start = 0
			if _last_attack in ["reel","slam","avalanche"]:
				POSES.play(sprite,[0,1,0],_state_timer,_recovery_duration)
			else:
				POSES.play(sprite, [recover_start, 3, 0], _state_timer, _recovery_duration - 0.14)
		State.ENRAGE:
			if _state_timer < 1.05:
				POSES.play(sprite, [0, 3, 7, 3, 8], _state_timer, 1.05)
			else:
				POSES.play(sprite, [8, 9, 3, 0], _state_timer-1.05, 0.5)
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
	punch_area.monitoring = false
	slam_area.monitoring = false
	avalanche_area.monitoring = false
	velocity.x = 0.0
	_set_facing(_player.global_position.x - global_position.x if is_instance_valid(_player) else -1.0)
	_change_state(State.SLAM_LAND)
	if _using_generated_sheet:
		_haul_entry()
	else:
		_finish_intro()

func _finish_intro() -> void:
	_combat_grace_timer = maxf(_combat_grace_timer, 1.35)
	_recovery_duration = 0.80
	_narrative_intro_active = false
	_change_state(State.RECOVERY)
	counter_open = false

func _haul_entry() -> void:
	# Lift the entire linkage, then separate the two halves on impact.
	_set_chain_pull(0.0)
	var strike := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	strike.tween_method(_set_chain_pull, 0.0, 1.0, 0.38)
	strike.tween_method(_set_chain_pull, 1.0, 2.0, 0.16)
	strike.finished.connect(_settle_intro)

func _settle_intro() -> void:
	_spawn_narrative_chains()
	var settle := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	settle.tween_method(_set_chain_pull, 2.0, 3.0, 0.34)
	settle.finished.connect(_finish_intro)

func _set_chain_pull(t: float) -> void:
	if t < 1.0:
		POSES.play(sprite, [0,3,8], t, 1.0)
	elif t < 2.0:
		POSES.play(sprite, [8,9], t-1.0, 1.0)
	else:
		POSES.play(sprite, [9,3,0], t-2.0, 1.0)

func _spawn_narrative_chains() -> void:
	const Imprint := preload("res://scripts/effects/KeeperImprint.gd")
	Imprint.place(self, Imprint.Kind.LINKS, _RUSH_FOOT + Vector2.UP * 12.0)

func _set_facing(dir: float) -> void:
	if is_zero_approx(dir):
		return
	_facing = signf(dir)
	if sprite != null:
		sprite.flip_h = _facing < 0.0
	if punch_area != null:
		punch_area.position.x = 62.0 * _facing
	if avalanche_area != null:
		avalanche_area.position.x = 110.0 * _facing

func _physics_process(delta: float) -> void:
	if _is_dead:
		return

	_state_timer += delta
	_slam_timer = max(_slam_timer - delta, 0.0)
	_avalanche_timer = max(_avalanche_timer - delta, 0.0)
	_punch_cooldown = maxf(0,_punch_cooldown-delta)
	_sweep_timer = max(_sweep_timer - delta, 0.0)
	_rush_timer = max(_rush_timer - delta, 0.0)
	_stagger_lockout_timer = max(_stagger_lockout_timer - delta, 0.0)
	_combat_grace_timer = max(_combat_grace_timer - delta, 0.0)

	if not is_on_floor():
		velocity.y += gravity * delta
	if _narrative_intro_active:
		velocity.x = 0.0
		move_and_slide()
		return

	if not _phase2 and state not in [State.SLAM_AIR, State.SLAM_LAND] and float(hp) / float(max_hp) <= 0.45:
		_enter_phase2()

	match state:
		State.IDLE:
			velocity.x = 0.0
			if is_instance_valid(_player):
				_change_state(State.ROAM)
		State.ROAM:
			_do_roam(delta)
		State.PUNCH_WINDUP:
			var plant := smoothstep(0.15,0.40,_state_timer)
			velocity.x = (_brace_from+_punch_step*plant-global_position.x)/delta
			if _telegraph != null:
				_telegraph.gather(_RUSH_FOOT, _state_timer / 0.4)
			if _state_timer >= 0.4:
				punch_area.monitoring = true
				_attack_hit_done = false
				_last_attack = "punch"
				_change_state(State.PUNCH)
				SoundManager.play_enemy_action(self, SoundManager.Action.HEAVY)
		State.PUNCH:
			velocity.x = 0.0
			if _state_timer >= 0.18:
				punch_area.monitoring = false
				_punch_cooldown = 2.33
				_recovery_duration = 0.65
				_change_state(State.RECOVERY)
		State.SLAM_WINDUP:
			velocity.x = 0.0
			_telegraph.gather(_RUSH_FOOT, _state_timer / _CHAIN_LIFT)
			if _state_timer >= _CHAIN_LIFT:
				_change_state(State.SLAM_AIR)
		State.SLAM_AIR:
			# Only the suspended weight leaves the ground.
			velocity.x = 0.0
			if _state_timer >= _CHAIN_FLIGHT:
				_attack_hit_done = false
				_last_attack = "slam"
				slam_area.position = to_local(_slam_mark) + Vector2.UP*22
				slam_area.monitoring = true
				SoundManager.play_enemy_action(self, SoundManager.Action.HEAVY)
				_change_state(State.SLAM_LAND)
		State.SLAM_LAND:
			if _state_timer >= 0.16: slam_area.monitoring = false
			var tension := sin(PI * smoothstep(0.18, 0.49, _state_timer))
			velocity.x = clampf(_slam_mark.x-global_position.x, -290, 290) * tension * 1.4
			if _rake_armed and _state_timer >= 0.16:
				if _attack_hit_done or not _has_runout():
					_rake_armed = false
					_telegraph.hide_warning()
				else:
					_signal_weight((_state_timer - 0.16) / (_CHAIN_LAND - 0.16))
			if _state_timer >= _CHAIN_LAND:
				_slam_timer = slam_cooldown
				_recovery_duration = 0.55
				if _rake_armed:
					_begin_rake()
				else:
					_change_state(State.RECOVERY)
		State.RAKE:
			velocity.x = 0.0
			_sweep_contact(delta)
			if _state_timer >= _RAKE_TIME:
				_recovery_duration = 0.75
				_change_state(State.RECOVERY)
		State.AVALANCHE_CAST:
			velocity.x = 0.0
			if _state_timer < _SNOW_HIT:
				_telegraph.gather(_RUSH_FOOT, _state_timer / _SNOW_HIT)
			elif _state_timer - delta < _SNOW_HIT:
				_telegraph.hide_warning()
				SoundManager.play_enemy_action(self, SoundManager.Action.HEAVY)
			avalanche_area.monitoring = _snow_active()

			if _state_timer >= _SNOW_SETTLE:
				avalanche_area.monitoring = false
				_avalanche_timer = avalanche_cooldown
				_recovery_duration = 0.70
				_change_state(State.RECOVERY)
		State.SWEEP_WINDUP:
			velocity.x = 0.0
			if _telegraph != null:
				_telegraph.gather(_RUSH_FOOT, _state_timer / 0.46)
			if _state_timer >= 0.46:
				_attack_hit_done = false
				_last_attack = "sweep"
				_sweep_timer = sweep_cooldown
				_change_state(State.SWEEP)
				SoundManager.play_enemy_action(self, SoundManager.Action.SWISH)
		State.SWEEP:
			velocity.x = _facing * 76.0 * sin(PI*clampf(_state_timer/_SWEEP_TIME,0,1))
			_sweep_contact(delta)
			if _state_timer >= _SWEEP_TIME:
				_change_state(State.TENSION)
		State.TENSION:
			velocity.x = 0
			if _feed_chain:
				_signal_weight(_state_timer / _TENSION)
			else:
				_telegraph.gather(_RUSH_FOOT, _state_timer / _TENSION)
			if _state_timer >= _TENSION:
				_attack_hit_done = false
				if _feed_chain:
					_linked = true
					_change_state(State.PAYOUT)
					SoundManager.play_enemy_action(self, SoundManager.Action.SWISH)
				else:
					_begin_reel()
		State.PAYOUT:
			velocity.x = 0
			_sweep_contact(delta)
			if _state_timer >= _FEED_TIME:
				_begin_reel()
		State.REEL:
			velocity.x = 0
			_sweep_contact(delta)
			if _state_timer >= _reel_time():
				_empty_reels = mini(2, _empty_reels+1) if not _attack_hit_done else 0
				if not _link_after_reel():
					_recovery_duration = 0.55
					_change_state(State.RECOVERY)
		State.RUSH_WINDUP:
			# Plant the back foot; the end of the skid stays on the committed ice.
			var tuck := smoothstep(0.04,0.39,_state_timer)
			velocity.x = (lerpf(_brace_from,_brace_x,tuck)-global_position.x)/maxf(delta,0.001)
			_run.gather(_RUSH_FOOT, _state_timer / _RUSH_TELL)
			if _state_timer >= _RUSH_TELL:
				_last_attack = "rush"
				velocity.x = 0.0
				_change_state(State.RUSHING)
				SoundManager.play_enemy_action(self, SoundManager.Action.RUSH)
		State.RUSHING:
			var drive := smoothstep(0,0.10,_state_timer)*(1-smoothstep(_RUSH_TIME-0.19,_RUSH_TIME,_state_timer))
			velocity.x = _facing*rush_speed*drive*1.38
			if _state_timer >= 0.095 and _state_timer <= _RUSH_ACTIVE:
				_hit_player_in_box(132.0, 70.0, rush_damage, "奥尔玛冰峰冲撞")
			if is_on_wall() or _state_timer >= _RUSH_TIME:
				velocity.x = 0.0
				_change_state(State.RUSH_RECOVER)
		State.RUSH_RECOVER:
			_reposition_during_recovery(delta, 0.55, 158.0, move_speed * 0.82)
			if _state_timer >= 0.55:
				_rush_timer = rush_cooldown * (0.78 if _phase2 else 1.0)
				if not _link_after_rush():
					_change_state(State.ROAM)
		State.RECOVERY:
			_reposition_during_recovery(delta, _recovery_duration, 150.0, move_speed * 0.76)
			if _state_timer >= _recovery_duration:
				_change_state(State.ROAM)
		State.ENRAGE:
			velocity.x = 0.0
			if _telegraph != null and not _enrage_quake_done:
				_telegraph.gather(_RUSH_FOOT, _state_timer / 1.05)
			if _state_timer >= 1.05 and not _enrage_quake_done:
				_enrage_quake_done = true
				SoundManager.play_enemy_action(self, SoundManager.Action.HEAVY)
				_telegraph.hide_warning()
				_hit_player_in_radius(185.0, 80.0, quake_damage, "奥尔玛山崩震击")
				_flash_body(Color(1.7, 1.95, 2.2, 1.0), 0.08, 0.18)
			if _state_timer >= 1.55:
				_slam_timer = 0.0
				_avalanche_timer = min(_avalanche_timer, 0.45)
				_rush_timer = min(_rush_timer, 0.85)
				_change_state(State.ROAM)
		State.HURT:
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			if _state_timer >= (0.18 if _phase2 else 0.26):
				_change_state(State.ROAM)

	move_and_slide()
	var hit_arena_edge := _clamp_to_arena()
	if hit_arena_edge:
		if state == State.RUSHING:
			velocity.x = 0.0
			_change_state(State.RUSH_RECOVER)

	if state == State.RUSHING:
		_run.wake(_RUSH_FOOT, _facing, _state_timer / _RUSH_TIME)
	_update_visual()
	_pose_load(delta)
	var changing_side := state in [State.ROAM,State.RECOVERY,State.RUSH_RECOVER]
	_pivot.turn(sprite,changing_side or (_pivot.visible and _state_timer < 0.14),_sole(),delta)
	_stamp.queue_redraw()

# One continuation per opener. A wall or a landed hit ends the string;
# crossing behind the weight never turns an attack already in flight.
func _has_runout() -> bool:
	if not is_instance_valid(_player): return false
	var x := _player.global_position.x
	return arena_max_x <= arena_min_x or minf(x - arena_min_x, arena_max_x - x) > 128.0

# Extra links only unwind against a retreat. The winch has to take up
# the slack on the following swing before it can pay out again.
func _can_feed_chain() -> bool:
	if not _phase2 or _linked or _spent_feed or _sweep_connected or not _has_runout():
		return false
	var ahead := (_player.global_position.x - global_position.x) * _facing
	if ahead < 185 or ahead > 302: return false
	var edge := arena_max_x if _facing > 0 else arena_min_x
	return arena_max_x <= arena_min_x or absf(edge - global_position.x) >= _LONG_TIP.x

func _signal_weight(progress: float) -> void:
	# The weight is drawn above the tell. Keep the flare over its lifting eye.
	_telegraph.cast(_stamp_tip() * Vector2(_facing, 1) + Vector2.UP * 43, progress)

func _begin_reel() -> void:
	# The long swing and its return share a single contact.
	_last_attack = "reel"
	_change_state(State.REEL)
	SoundManager.play_enemy_action(self, SoundManager.Action.HEAVY)

func _link_after_reel() -> bool:
	if not _phase2 or _linked or _sweep_connected or _attack_hit_done or _rush_timer > 0 or not _has_runout():
		return false
	var ahead := (_player.global_position.x - global_position.x) * _facing
	if ahead < 88 or ahead > 303: return false
	_linked = true
	_empty_reels = 0
	_change_state(State.RUSH_WINDUP)
	return true

func _link_after_rush() -> bool:
	if not _phase2 or _linked or _attack_hit_done or not counter_open or not _has_runout():
		return false
	var ahead := (_player.global_position.x - global_position.x) * _facing
	if ahead < 76 or ahead > slam_range: return false
	if ahead <= 184.0 and _sweep_timer <= 0:
		_change_state(State.SWEEP_WINDUP)
	elif ahead >= 112.0 and _slam_timer <= 0:
		_change_state(State.SLAM_WINDUP)
	else:
		return false
	_linked = true
	return true

func _begin_rake() -> void:
	_linked = true
	_attack_hit_done = false
	_rake_start = to_local(_slam_mark) * Vector2(_facing, 1) + Vector2.UP * 21
	var reach := minf(slam_range, _rake_start.x + 113.0)
	if arena_max_x > arena_min_x:
		var edge := arena_max_x if _facing > 0 else arena_min_x
		reach = minf(reach, absf(edge - global_position.x))
	_rake_end = Vector2(reach, 30)
	_change_state(State.RAKE)
	SoundManager.play_enemy_action(self, SoundManager.Action.RUSH)

func _rake_tip(age: float) -> Vector2:
	if age < _RAKE_OUT:
		return _rake_start.lerp(_rake_end, smoothstep(0, _RAKE_OUT, age))
	return _rake_end.lerp(_HOME_TIP, smoothstep(_RAKE_OUT, _RAKE_TIME, age))

func _swing(t: float) -> Vector2:
	var u := smoothstep(0,1,clampf(t,0,1))
	return _DRAWN_TIP.bezier_interpolate(Vector2(31,-87),Vector2(157,-29),_EXTENDED_TIP,u)

func _sweep_contact(dt: float) -> void:
	if _attack_hit_done or not is_instance_valid(_player):
		return
	var local := to_local(_player.global_position)*Vector2(_facing,1)
	var now := _stamp_tip()
	var before := _swing((_state_timer-dt)/_SWEEP_TIME)
	if state == State.PAYOUT: before = _feed_tip(_state_timer-dt)
	if state == State.REEL: before = _reel_tip(_state_timer-dt)
	if state == State.RAKE: before = _rake_tip(_state_timer-dt)
	var nearest := Geometry2D.get_closest_point_to_segment(local,before,now)
	if local.x>=0 and local.distance_to(nearest)<34:
		_attack_hit_done = true
		var source := "第三锁链锤"
		if state == State.RAKE: source = "奥尔玛拖锤"
		elif _feed_chain: source = "奥尔玛放链"
		_player.take_damage(sweep_damage, global_position, source, RiderImpact.HEAVY)

func _feed_tip(age: float) -> Vector2:
	return _EXTENDED_TIP.lerp(_LONG_TIP, smoothstep(0, _FEED_TIME, age))

func _reel_time() -> float:
	return 0.50 if _feed_chain else _REEL

func _reel_tip(age: float) -> Vector2:
	var start := _LONG_TIP if _feed_chain else _EXTENDED_TIP
	return start.bezier_interpolate(Vector2(start.x-25,41),Vector2(70,38),_HOME_TIP,smoothstep(0,_reel_time(),age))

func _stamp_tip() -> Vector2:
	match state:
		State.AVALANCHE_CAST:
			var impact := _SNOW_IMPACT
			if _state_timer < _SNOW_LIFT:
				return _HOME_TIP.bezier_interpolate(Vector2(88,-53), Vector2(26,-130), _CAST_TIP, smoothstep(0, _SNOW_LIFT, _state_timer))
			if _state_timer < _SNOW_HIT:
				return _CAST_TIP.bezier_interpolate(Vector2(46,-172), Vector2(75,-85), impact, inverse_lerp(_SNOW_LIFT, _SNOW_HIT, _state_timer))
			return impact.lerp(_HOME_TIP, smoothstep(_SNOW_END, _SNOW_SETTLE, _state_timer))
		State.SWEEP_WINDUP: return _HOME_TIP.lerp(_DRAWN_TIP,smoothstep(0,0.46,_state_timer))
		State.SWEEP: return _swing(_state_timer/_SWEEP_TIME)
		State.TENSION: return _EXTENDED_TIP
		State.PAYOUT: return _feed_tip(_state_timer)
		State.REEL: return _reel_tip(_state_timer)
		State.RAKE: return _rake_tip(_state_timer)
		State.RUSH_WINDUP:
			return _HOME_TIP.lerp(Vector2(12,35),smoothstep(0.04,_RUSH_TELL,_state_timer))
		State.RUSHING:
			return Vector2(12,35).bezier_interpolate(Vector2(-73,28),Vector2(-34,39),Vector2(53,22),clampf(_state_timer/_RUSH_TIME,0,1))
		State.RUSH_RECOVER:
			return _brake_tip.lerp(_HOME_TIP,smoothstep(0,0.40,_state_timer))
		State.RECOVERY:
			if _last_attack=="sweep":
				return _EXTENDED_TIP.lerp(_HOME_TIP,smoothstep(0,_recovery_duration,_state_timer))
		State.SLAM_WINDUP:
			return _HOME_TIP.bezier_interpolate(Vector2(88,-53),Vector2(26,-130),_CAST_TIP,smoothstep(0,_CHAIN_LIFT,_state_timer))
		State.SLAM_AIR, State.SLAM_LAND:
			if _narrative_intro_active: return _HOME_TIP
			var hit := to_local(_slam_mark)*Vector2(_facing,1) + Vector2.UP*21
			if state == State.SLAM_AIR:
				return _CAST_TIP.bezier_interpolate(Vector2(hit.x*0.42,-191),Vector2(hit.x,-123),hit,
					clampf(_state_timer/_CHAIN_FLIGHT,0.0,1.0))
			if _rake_armed: return hit
			return hit.lerp(_HOME_TIP,smoothstep(0.31,_CHAIN_LAND,_state_timer))
	return _HOME_TIP+Vector2(0,1.8*sin(_state_timer*6))*minf(1,absf(velocity.x)/60)

func _draw_stamp() -> void:
	var c := _stamp
	if state == State.AVALANCHE_CAST and _state_timer >= _SNOW_LIFT:
		# Loose powder lifts over the same strip that breaks on impact.
		var rise := smoothstep(_SNOW_LIFT, _SNOW_HIT, _state_timer)
		var settle := smoothstep(_SNOW_END, _SNOW_SETTLE, _state_timer)
		var height := (54.0 if _state_timer >= _SNOW_HIT else 15.0 * rise) * (1.0 - settle)
		var span := ($AvalancheArea/AvalancheCollision.shape as RectangleShape2D).size.x
		c.draw_set_transform(Vector2(avalanche_area.position.x, _RUSH_FOOT.y), 0, Vector2(_facing, 1))
		for i in 3:
			var h := height * (1.0 if i == 1 else 0.83)
			var x := span * (-0.5 + i * 0.30)
			c.draw_texture_rect_region(_DUST.POWDER, Rect2(x, -h, span * 0.4, h), _DUST.SPRAY, Color(0.85,0.96,1,rise*(1.0-settle)))
		# A denser plume marks the hammer itself before the snow breaks.
		var head := _SNOW_IMPACT.x - absf(avalanche_area.position.x)
		var plume := Rect2(head - _STAMP_RADIUS, -height * 1.4, _STAMP_RADIUS * 2, height * 1.4)
		c.draw_texture_rect_region(_DUST.POWDER, plume, _DUST.SPRAY, Color(1, 1, 1, rise * (1.0 - settle)))
		c.draw_set_transform(Vector2.ZERO)
	if state == State.SLAM_LAND and not _narrative_intro_active and _state_timer < 0.31:
		var foam := 1.0 - smoothstep(0.0,0.31,_state_timer)
		for dir in [-1,1]:
			c.draw_set_transform(to_local(_slam_mark),0,Vector2(dir,1))
			c.draw_texture_rect_region(_DUST.POWDER, Rect2(-9,-52*foam,86,54*foam),_DUST.SPRAY,Color(1,0.95,0.84,foam))
		c.draw_set_transform(Vector2.ZERO)
	var side := _pivot.direction() if _pivot.visible else _facing
	var weight := _stamp_tip()*Vector2(side,1)
	# The winch sits on the brass waist plate, not between the knees.
	var hand := sprite.transform*Vector2(16*side,58 if sprite.texture == CAST else 18)
	if state in [State.RAKE, State.PAYOUT]:
		var previous := _rake_tip(_state_timer - 0.016) if state == State.RAKE else _feed_tip(_state_timer - 0.016)
		var travel := weight.x - side * previous.x
		var trail := signf(travel) if not is_zero_approx(travel) else side
		var opacity := smoothstep(0.0, 8.0, absf(travel))
		c.draw_set_transform(Vector2(weight.x, 46), 0, Vector2(trail, 1))
		c.draw_texture_rect_region(_DUST.POWDER, Rect2(-63,-31,65,32), _DUST.SPRAY, Color(0.88,0.96,1,opacity))
		c.draw_set_transform(Vector2.ZERO)
	var pull := weight.direction_to(hand)
	var extension := smoothstep(55.0, 143.0, weight.distance_to(hand))
	var iron_scale := 1.0 + 0.46 * extension
	var tip := weight + pull * minf(21.0 * iron_scale, weight.distance_to(hand) * 0.78)
	var slack := minf(18.0,tip.distance_to(hand)*0.17)
	# Hoisting and paying out straighten the same links that go slack on impact.
	var taut := 0.0
	match state:
		State.SLAM_LAND:
			if _rake_armed: taut = smoothstep(0.16, _CHAIN_LAND, _state_timer)
		State.RAKE: taut = 1.0 - smoothstep(0.52, _RAKE_TIME, _state_timer)
		State.TENSION: taut = smoothstep(0.0, _TENSION, _state_timer)
		State.PAYOUT: taut = 1.0
		State.REEL: taut = 1.0 - smoothstep(0.0, _reel_time(), _state_timer)
	slack *= 1.0 - 0.93 * taut
	var bend := (hand+tip)*0.5+Vector2(0,slack)
	var links := maxi(2,ceili(tip.distance_to(hand)/10.0))
	for i in links:
		var t := float(i)/links
		var p := hand.bezier_interpolate(bend,bend,tip,t)
		var next := hand.bezier_interpolate(bend,bend,tip,(i+1.0)/links)
		var normal := (next-p).normalized().orthogonal()*(2.2 if i%2==0 else 0.8)
		var eye := PackedVector2Array([p,p.lerp(next,0.27)+normal,p.lerp(next,0.7)+normal,next,
			p.lerp(next,0.7)-normal,p.lerp(next,0.27)-normal,p])
		c.draw_polyline(eye,Color("#303c47"),3.2,true)
		c.draw_polyline(eye,Color("#a39581"),1.4,true)
		c.draw_line(eye[1],eye[2],Color("#eee0bc"),1,true)
	# Rotate the lifting eye toward the last link. The iron block remains
	# centred on the swept contact point at every angle of the swing.
	c.draw_set_transform(weight, Vector2.UP.angle_to(pull), Vector2.ONE * iron_scale)
	var steel := Color.WHITE if _phase2 else Color(0.84,0.92,1.02)
	var heat := Color(1.72,1.43,1.21) if _phase2 else Color(1.43,1.28,1.10)
	c.draw_texture_rect_region(_pivot.texture, Rect2(-18,-28,36,46), Rect2(1168,610,222,286),
		steel.lerp(heat, extension))

# The casting atlas adds 80 px above the same boot to contain the raised arm.
func _rush_progress() -> float:
	var t := clampf(_state_timer / _RUSH_TIME, 0.0, 1.0)
	return 0.64 * t + 0.36 * smoothstep(0.0, 0.46, t)

func _sole() -> float:
	return 297.0 if sprite.texture == CAST else 217.0

func _pose_load(dt: float) -> void:
	var tilt := 0.0
	var squash := 0.0
	match state:
		State.HURT:
			squash = 0.065 * (1.0 - smoothstep(0.03, 0.18, _state_timer))
			tilt = -squash * 1.65
		State.PUNCH_WINDUP:
			squash = 0.071*sin(PI*smoothstep(0.0,0.4,_state_timer))
			tilt = lerpf(-0.05,0.115,smoothstep(0.18,0.4,_state_timer))
		State.PUNCH:
			tilt = 0.115*(1.0-smoothstep(0.07,0.18,_state_timer))
		State.SLAM_WINDUP,State.SWEEP_WINDUP:
			squash = 0.095*smoothstep(0,0.44,_state_timer)
			tilt = -squash
		State.SWEEP: tilt = lerpf(-0.09,0.13,smoothstep(0,_SWEEP_TIME,_state_timer))
		State.TENSION:
			var draw := smoothstep(0, _TENSION, _state_timer)
			tilt = 0.13 - (0.19 * draw if _feed_chain else 0.0)
			squash = 0.1 * draw
		State.PAYOUT:
			var cast := smoothstep(0, _FEED_TIME, _state_timer)
			tilt = lerpf(-0.06, 0.13, cast)
			squash = 0.1 - 0.065 * sin(PI * cast)
		State.REEL:
			tilt = lerpf(0.13,-0.06,smoothstep(0,_reel_time(),_state_timer))
			squash = 0.1*(1.0-smoothstep(0,_reel_time(),_state_timer))
		State.RUSH_WINDUP:
			squash = 0.095*smoothstep(0,0.42,_state_timer)
			tilt = -0.09*sin(PI*_state_timer/_RUSH_TELL)
		State.RUSH_RECOVER:
			tilt = -0.07*sin(PI*_state_timer/0.55)
			squash = 0.085*sin(PI*_state_timer/0.55)
		State.RUSHING:
			var push := smoothstep(0.0, 0.13, _state_timer)
			var skid := smoothstep(_RUSH_TIME - 0.19, _RUSH_TIME, _state_timer)
			squash = 0.095 * (1.0 - push) + 0.072 * skid
			tilt = 0.12 * push - 0.19 * skid
		State.SLAM_AIR:
			squash = -0.045
			tilt = lerpf(-0.09,0.14,smoothstep(0,_CHAIN_FLIGHT,_state_timer))
		State.SLAM_LAND:
			squash = 0.12*(1-smoothstep(0,0.28,_state_timer))
			if _rake_armed:
				tilt = 0.105 * smoothstep(0.14, _CHAIN_LAND, _state_timer)
				squash += 0.075 * smoothstep(0.24, _CHAIN_LAND, _state_timer)
		State.RAKE:
			var heave := smoothstep(0.15, 0.52, _state_timer)
			var settle := 1.0 - smoothstep(0.52, _RAKE_TIME, _state_timer)
			squash = 0.075 * (1.0 - heave)
			tilt = lerpf(0.105, -0.14, heave) * settle
		State.ROAM: tilt = 0.032*clampf(absf(velocity.x)/move_speed,0,1)
	var ease := 1.0-exp(-22*dt)
	var kick := _reaction.step(dt)
	squash += 0.31 * absf(kick)
	sprite.rotation = lerp_angle(sprite.rotation,_facing*tilt + kick,ease)
	sprite.scale = sprite.scale.lerp(_GENERATED_SPRITE_SCALE*Vector2(1+squash*0.44,1-squash),ease)
	var boot := Vector2(0,(sprite.get_rect().position.y+_sole())*sprite.scale.y)
	sprite.position = Vector2.DOWN*46-boot.rotated(sprite.rotation)

func _do_roam(delta: float) -> void:
	if _combat_grace_timer > 0.0:
		velocity.x = 0.0
		return
	if not is_instance_valid(_player):
		velocity.x = 0.0
		_change_state(State.IDLE)
		return
	var dist: float = global_position.distance_to(_player.global_position)
	var dir: float = sign(_player.global_position.x - global_position.x)
	var x_dist: float = absf(_player.global_position.x - global_position.x)
	var y_dist: float = absf(_player.global_position.y - global_position.y)
	_set_facing(dir if not is_zero_approx(dir) else _facing)
	var candidates: Array[String] = []
	# Once the foundry is hot the fist gives way to three ranges of chain play.
	# A rider who stays under the head can punish the cast before the pull.
	var reply := ""
	if _phase2:
		if _sweep_timer <= 0.0 and x_dist <= 191.0 and y_dist <= 70.0:
			candidates.append("sweep")
		var under_chain := _last_attack == "reel" and x_dist > melee_range
		if _rush_timer <= 0.0 and (x_dist >= 131.0 or under_chain) and x_dist <= rush_range and y_dist <= 96.0:
			candidates.append("rush")
		if _slam_timer <= 0.0 and x_dist >= 105.0 and dist <= slam_range:
			candidates.append("slam")
		var away := _player.velocity.x*dir
		if _empty_reels >= 2 and away > -120.0:
			reply = "rush"
		elif away < -120.0:
			reply = "sweep"
		elif away > 115.0 or x_dist > 265 or (under_chain and x_dist < 117):
			reply = "rush"
		elif absf(away) < 30.0 and x_dist > 155:
			reply = "slam"
	else:
		if _punch_cooldown <= 0 and x_dist <= melee_range+88.0 and y_dist <= 64.0:
			candidates.append("punch")
		if _player.velocity.x*dir < -90 or x_dist <= 107: reply = "punch"
		elif _player.velocity.x*dir > 114: reply = "slam"
		if _slam_timer <= 0.0 and x_dist >= 78 and dist <= slam_range:
			candidates.append("slam")
		if _avalanche_timer <= 0.0 and dist <= avalanche_range:
			candidates.append("avalanche")
	# Alternating two candidate pairs must not lock the same answer to each beat.
	var beat := _attack_cycle + floori(_attack_cycle/2.0) + floori(_attack_cycle/5.0)
	var selected_attack := _COMBAT_RULES.choose_attack(candidates, _last_attack, beat, reply)
	if not selected_attack.is_empty():
		_attack_cycle += 1
		match selected_attack:
			"punch": _change_state(State.PUNCH_WINDUP)
			"sweep": _change_state(State.SWEEP_WINDUP)
			"rush":
				_empty_reels = 0
				_change_state(State.RUSH_WINDUP)
			"slam": _change_state(State.SLAM_WINDUP)
			"avalanche":
				_last_attack = "avalanche"
				_change_state(State.AVALANCHE_CAST)
		return
	var catchup_multiplier := 1.26 if x_dist > 280.0 else 1.0
	var approach_speed := move_speed * (1.16 if _phase2 else 1.0) * catchup_multiplier
	var desired := _COMBAT_RULES.get_spacing_velocity(
		_player.global_position.x - global_position.x, 120.0, 215.0,
		approach_speed, move_speed * 0.68
	)
	velocity.x = move_toward(velocity.x,desired,410.0*delta)

func _reposition_during_recovery(delta: float, duration: float, distance: float, speed: float) -> void:
	if not is_instance_valid(_player):
		velocity.x = move_toward(velocity.x, 0.0, 700.0 * delta)
		return
	var delta_x := _player.global_position.x - global_position.x
	if state != State.RUSH_RECOVER and _state_timer > duration - 0.14 and absf(delta_x) > 12.0:
		_set_facing(delta_x)
	# At the edge, the skiable run-out is behind the giant. Plant the
	# chain and recoil toward the middle instead of pinning the rider.
	if _phase2 and _last_attack in ["rush","reel"] and arena_max_x > arena_min_x:
		var margin := minf(_player.global_position.x - arena_min_x, arena_max_x - _player.global_position.x)
		if margin < 76.0 and absf(delta_x) < 230.0:
			var center := (arena_min_x + arena_max_x)*0.5
			var roll := clampf(_state_timer / duration,0.0,1.0)
			var release := signf(center-global_position.x)*335.0*sin(PI*roll)
			velocity.x = move_toward(velocity.x,release,2100.0*delta)
			return
	velocity.x = _COMBAT_RULES.get_recovery_velocity(
		velocity.x, delta_x, _state_timer, duration, distance, speed, delta
	)

func _enter_phase2() -> void:
	Thaw.recognition(self, Thaw.Keeper.ORMA)
	_phase2 = true
	add_to_group(SoundManager.SECOND_PHASE_GROUP)
	slam_cooldown = 2.25
	avalanche_cooldown = 2.8
	sweep_cooldown = 3.10
	rush_cooldown = 3.26
	move_speed = 108.0
	_slam_timer = 0.0
	_avalanche_timer = 0.65
	_rush_timer = 1.1
	_enrage_quake_done = false
	if sprite != null:
		sprite.modulate = Color(1.0, 1.12, 1.22, 1.0)
	_change_state(State.ENRAGE)

func get_phase_attack_set() -> Array[String]:
	if _phase2:
		return ["slam", "sweep", "rush"]
	return ["punch", "slam", "avalanche"]

func get_phase_skill() -> String:
	return "enrage" if _phase2 else ""

func _apply_detect_range() -> void:
	if detect_collision != null and detect_collision.shape is CircleShape2D:
		(detect_collision.shape as CircleShape2D).radius = detect_range

func _clamp_to_arena() -> bool:
	if arena_max_x <= arena_min_x:
		return false
	var clamped_x: float = clampf(global_position.x, arena_min_x, arena_max_x)
	if not is_equal_approx(clamped_x, global_position.x):
		global_position.x = clamped_x
		velocity.x = 0.0
		return true
	return false

func _hit_player_in_box(forward_range: float, half_height: float, damage: int, source_name: String) -> bool:
	if _attack_hit_done or not is_instance_valid(_player):
		return false
	var offset: Vector2 = _player.global_position - global_position
	if offset.x * _facing < 0.0:
		return false
	if absf(offset.x) <= forward_range and absf(offset.y) <= half_height:
		_attack_hit_done = true
		_player.take_damage(damage, global_position, source_name, RiderImpact.HEAVY)
		return true
	return false

func _hit_player_in_radius(radius: float, half_height: float, damage: int, source_name: String) -> bool:
	if not is_instance_valid(_player):
		return false
	var offset: Vector2 = _player.global_position - global_position
	if absf(offset.x) <= radius and absf(offset.y) <= half_height:
		_player.take_damage(damage, global_position, source_name, RiderImpact.HEAVY)
		return true
	return false

func blade_reply() -> int:
	return RiderImpact.Reply.DRIVE


func take_damage(amount: int, hit_pos: Vector2 = Vector2.ZERO) -> bool:
	if _is_dead:
		return false
	_reaction.kick(global_position.x - hit_pos.x, 0.087 if counter_open else 0.042)
	var answered := amount > 0 and counter_open
	if answered:
		counter_open = false
		GameManager.on_boss_hit()
	hp -= amount
	if hp <= 0:
		_die()
		return answered
	_flash_body(Color(2.0, 2.0, 2.0, 1.0), 0.05, 0.12)
	if _should_stagger_from_hit():
		var dir: float = sign(global_position.x - (hit_pos.x if hit_pos != Vector2.ZERO else global_position.x - 1.0))
		velocity.x = dir * (64.0 if _phase2 else 90.0)
		_stagger_lockout_timer = stagger_lockout * (0.65 if _phase2 else 1.0)
		_change_state(State.HURT)
	return answered

func _should_stagger_from_hit() -> bool:
	if _stagger_lockout_timer > 0.0:
		return false
	if state != State.IDLE and state != State.ROAM:
		return false
	return true

func _flash_body(color: Color, in_time: float, out_time: float) -> void:
	if sprite == null:
		return
	var target := Color(1.0, 1.12, 1.22, 1.0) if _phase2 else Color(1.0, 1.0, 1.0, 1.0)
	var tween: Tween = create_tween()
	tween.tween_property(sprite, "modulate", color, in_time)
	tween.tween_property(sprite, "modulate", target, out_time)

func _die() -> void:
	if _is_dead: return
	_is_dead = true
	Thaw.release(self, Thaw.Keeper.ORMA)
	_change_state(State.DEAD)
	_stamp.hide()
	GameManager.set_story_flag("boss3_defeated", true)
	GameManager.gain_exp(exp_reward)
	GameManager.award_keeper_gold(gold_reward, get_parent(), global_position)
	GameManager.evolve()
	defeated.emit()
	GameManager.on_enemy_killed()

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

func _on_punch_area_body_entered(body: Node) -> void:
	if state == State.PUNCH and not _attack_hit_done and body.has_method("take_damage"):
		_attack_hit_done = true
		body.take_damage(punch_damage, global_position, "奥尔玛重拳", RiderImpact.HEAVY)

func _on_slam_area_body_entered(body: Node) -> void:
	if state == State.SLAM_LAND and not _attack_hit_done and body.has_method("take_damage"):
		_attack_hit_done = true
		body.take_damage(slam_damage, _slam_mark, "铸锁者坠锤", RiderImpact.HEAVY)

func _snow_active() -> bool:
	return state == State.AVALANCHE_CAST and _state_timer >= _SNOW_HIT and _state_timer < _SNOW_END

func _on_avalanche_area_body_entered(body: Node) -> void:
	if _snow_active() \
			and not _attack_hit_done and body.has_method("take_damage"):
		_attack_hit_done = true
		var gap := absf(to_local(body.global_position).x * _facing - _SNOW_IMPACT.x)
		var damage := avalanche_damage + (_STAMP_BONUS if gap <= _STAMP_RADIUS else 0)
		body.take_damage(damage, global_position, "奥尔玛雪崩冲击", RiderImpact.HEAVY)

var _posture := 0


func take_posture_damage(amount: int, hit_pos: Vector2 = Vector2.ZERO) -> bool:
	if _is_dead or state in [State.SLAM_AIR, State.ENRAGE, State.RECOVERY, State.RUSH_RECOVER, State.RAKE, State.PAYOUT]:
		return false
	if amount <= 0 or _stagger_lockout_timer > 0.0 or state in [State.RUSHING, State.SLAM_LAND, State.HURT]:
		return false
	_posture += amount
	if _posture < 36:
		return false
	_posture = 0
	var dir: float = sign(global_position.x - (hit_pos.x if hit_pos != Vector2.ZERO else global_position.x - 1.0))
	velocity.x = dir * 70.0
	_stagger_lockout_timer = maxf(4.0, stagger_lockout)
	_change_state(State.HURT)
	return true
