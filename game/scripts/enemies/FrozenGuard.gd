extends CharacterBody2D
# Boss 2 — 冻结守卫
# 守住正面，回锋换边。破盾之后以风刃替代盾击。

const _PLACEHOLDER_VISUALS := preload("res://scripts/systems/BossPlaceholderVisuals.gd")
const _BOSS_ATTACK_TELEGRAPH := preload("res://scripts/systems/BossAttackTelegraph.gd")
const _BOSS_REWARD_PICKUP_SCENE := preload("res://scenes/systems/BossRewardPickup.tscn")
const _COMBAT_RULES := preload("res://scripts/systems/EnemyCombatRules.gd")
const _ANIMATION_TIMELINE := preload("res://scripts/systems/EnemyAnimationTimeline.gd")
const FALL := preload("res://assets/generated/animation/wind_warden.webp")
const STANCE := preload("res://assets/generated/animation/warden_shield_step.webp")
const POINT_SHEET := preload("res://assets/generated/animation/warden_riposte.webp")
const WHIRL := preload("res://assets/generated/animation/warden_turncut.webp")
const GALE_DRAW := 0.72
const GUARD_TIME := 0.46
const GLIDE_TIME := 0.32
const POINT_TIME := 0.24
const SPIN_TELL := 0.61
const BASH_TELL := 0.43
const WALK_FRAMES := 24
const PLANT_TIME := 0.105
const Pivot := preload("res://scripts/effects/VaultPivot.gd")
const _GENERATED_SPRITE_SCALE := Vector2(1.14, 1.14)

signal defeated
signal _intro_settled

# ── Stats ──────────────────────────────────────────────────
@export var max_hp: int = 1030
@export var march_damage: int = 16
@export var spin_damage: int = 38
@export var riposte_damage: int = 42
@export var march_speed: float = 82.0
@export var gravity: float = 980.0
@export var detect_range: float = 500.0
@export var spin_range: float = 300.0
@export var glide_range: float = 385.0
@export var spin_cooldown: float = 2.16
@export var guard_cooldown: float = 2.27
@export var exp_reward: int = 380
@export var shield_bash_damage: int = 35
@export var shield_bash_speed: float = 210.0
@export var shield_bash_cooldown: float = 2.51
@export var arena_min_x: float = 0.0
@export var arena_max_x: float = 0.0

var hp: int = max_hp
var _is_dead: bool = false
var _shield_broken: bool = false
var _phase2: bool = false
var _spin_from := 0.0
var _spin_to := 0.0
var _brace_from := 0.0
var _brace_to := 0.0
var _glide_to := 0.0
var _deflected := false
var _crossed := false
var _retreat_from := 0.0
var _retreat_to := 0.0
var _replies := 0
var _footwork_ready := false
var _stride := 0.0
var _spin_timer: float = 2.0    # 初始冷却，防止开场立刻旋转
var _guard_timer := 0.55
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
	GUARD, GLIDE, RIPOSTE,
	BASH_WINDUP, BASHING,
	RECOVERY, STAGGER, HURT, DEAD,
	PEEL, GALE_WINDUP, GALE_CAST
}
var state: State = State.MARCH

@onready var sprite: Sprite2D = $Sprite2D
@onready var _gale := preload("res://scripts/enemies/WardenGale.gd").new()
@onready var _pivot := Pivot.new(Pivot.Kind.WARDEN)
@onready var shield_sprite: Sprite2D = $ShieldSprite
@onready var march_area: Area2D = $MarchArea
@onready var spin_area: Area2D = $SpinArea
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
	add_child(_gale)
	preload("res://scripts/effects/EnemyLivery.gd").apply(self)
	preload("res://scripts/systems/KeeperContact.gd").install(self, Vector2(74, 128), 24)
	_telegraph = _BOSS_ATTACK_TELEGRAPH.new()
	add_child(_telegraph)
	march_area.monitoring = false
	spin_area.monitoring = false
	# 敌人体在 layer 3
	set_collision_layer_value(1, false)
	set_collision_layer_value(3, true)
	march_area.set_collision_mask_value(1, false)
	march_area.set_collision_mask_value(2, true)
	spin_area.set_collision_mask_value(1, false)
	spin_area.set_collision_mask_value(2, true)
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
	sprite.texture = STANCE
	sprite.hframes = 10
	sprite.vframes = 6
	sprite.frame = 0
	sprite.scale = _GENERATED_SPRITE_SCALE
	_ANIMATION_TIMELINE.align_soles(sprite, $CollisionShape2D, 217.0)
	if shield_sprite != null:
		shield_sprite.visible = false
	_using_generated_sheet = true

var counter_open := false
var _reaction := _ANIMATION_TIMELINE.Recoil.new()
var _step_frame := 0

func _change_state(new_state: State) -> void:
	_step_frame = sprite.frame if state == State.MARCH and sprite != null else 0
	if new_state == State.MARCH and state in [State.PEEL, State.RECOVERY, State.STAGGER]:
		_stride = 0.0
	# A stop leading straight into recovery is one opening, not two.
	const OPENINGS := [State.RECOVERY, State.STAGGER]
	if new_state not in OPENINGS:
		counter_open = false
	elif state not in OPENINGS:
		counter_open = true
	if _telegraph != null:
		_telegraph.hide_warning()
	if new_state == State.RECOVERY and is_instance_valid(_player):
		_crossed = (_player.global_position.x-global_position.x)*_facing < -8.0
		if _crossed and not _attack_hit_done:
			_recovery_duration = maxf(_recovery_duration, 0.89)
	if new_state == State.PEEL:
		_retreat_from = global_position.x
		_retreat_to = _retreat_from - _facing * (155 if _phase2 else 118)
		if arena_max_x > arena_min_x:
			_retreat_to = clampf(_retreat_to, arena_min_x, arena_max_x)
		_footwork_ready = false
	if state == State.GALE_WINDUP and new_state != State.GALE_CAST:
		_gale.cancel()
	if new_state == State.GUARD:
		_deflected = false
		_brace_from = global_position.x
		var dx := _player.global_position.x - _brace_from if is_instance_valid(_player) else 0.0
		_set_facing(dx)
		# Give ground high on the shield. Commit to a stop short of the
		# opponent; neither the slide nor the point can swivel after this.
		_brace_to = _brace_from - _facing * clampf(164.0 - absf(dx), 18.0, 62.0)
		_glide_to = _brace_from + _facing * clampf(absf(dx) - 94.0, -18.0, 283.0)
		if arena_max_x > arena_min_x:
			_brace_to = clampf(_brace_to, arena_min_x, arena_max_x)
			_glide_to = clampf(_glide_to, arena_min_x, arena_max_x)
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
	# Keep the landing foot still between steps; distance, not a timer, drives walking.
	var duelling := state in [State.GUARD, State.GLIDE, State.RIPOSTE, State.PEEL, State.GALE_WINDUP, State.GALE_CAST] \
			or (state == State.RECOVERY and _last_attack in ["point","gale"])
	var spinning := state in [State.SPIN_WINDUP, State.SPINNING] or (state == State.RECOVERY and _last_attack == "spin")
	var page := WHIRL if spinning else (POINT_SHEET if duelling else STANCE)
	if state in [State.STAGGER, State.HURT, State.DEAD]:
		page = FALL
	# Finish the closest planted step instead of jumping from a long stride to guard.
	if (duelling or spinning or state == State.BASH_WINDUP) and _step_frame > 0 and _state_timer < PLANT_TIME:
		sprite.texture = STANCE
		var plant := WALK_FRAMES if _step_frame >= WALK_FRAMES / 2 else 0
		sprite.frame = roundi(lerpf(_step_frame, plant, smoothstep(0, PLANT_TIME, _state_timer))) % WALK_FRAMES
		return
	if sprite.texture != page: sprite.texture = page
	match state:
		State.MARCH:
			sprite.frame = roundi(_stride * WALK_FRAMES) % WALK_FRAMES
		State.SPIN_WINDUP:
			sprite.frame = roundi(21*smoothstep(0.068, SPIN_TELL, _state_timer))
		State.SPINNING:
			sprite.frame = 21 + roundi(29*clampf(_state_timer/0.32,0,1))
		State.PEEL:
			sprite.frame = roundi(14*sin(PI*clampf(_state_timer/0.43,0,1)))
		State.GALE_WINDUP:
			sprite.frame = roundi(26*smoothstep(0.065,GALE_DRAW,_state_timer))
		State.GALE_CAST:
			sprite.frame = 26+roundi(18*smoothstep(0,0.25,_state_timer))
		State.RECOVERY:
			if _last_attack.is_empty():
				sprite.frame = 0
				return
			# Bring the front boot back under the hips before turning on it.
			if _last_attack == "spin":
				sprite.frame = 50 + roundi(9 * smoothstep(0, _recovery_duration-0.14, _state_timer))
				return
			if _last_attack in ["point", "gale"]:
				sprite.frame = 44 + roundi(15 * smoothstep(0.0, _recovery_duration-0.12, _state_timer))
				return
			sprite.frame = 48 + roundi(11 * smoothstep(0, _recovery_duration - 0.12, _state_timer))
		State.GUARD:
			sprite.frame = roundi(12 * smoothstep(0.0, GUARD_TIME, _state_timer))
		State.GLIDE:
			sprite.frame = 12 + roundi(18 * clampf(_state_timer / GLIDE_TIME, 0.0, 1.0))
		State.RIPOSTE:
			sprite.frame = 30 + roundi(14 * smoothstep(0.0, POINT_TIME, _state_timer))
		State.BASH_WINDUP:
			sprite.frame = 24 + roundi(13 * smoothstep(0.085, BASH_TELL, _state_timer))
		State.BASHING:
			sprite.frame = 37 + roundi(11 * smoothstep(0.0, 0.34, _state_timer))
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
	velocity.x = 0.0
	_set_facing(_player.global_position.x - global_position.x if is_instance_valid(_player) else -1.0)
	_change_state(State.BASH_WINDUP)
	if _using_generated_sheet:
		_brace_entry()
		await _intro_settled
	_combat_grace_timer = maxf(_combat_grace_timer, 1.35)
	_recovery_duration = 0.75
	_narrative_intro_active = false
	_change_state(State.RECOVERY)
	counter_open = false

func _brace_entry() -> void:
	var brace := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	brace.tween_method(_set_shield_brace, 0.0, 1.0, 0.42)
	brace.finished.connect(_settle_intro)

func _settle_intro() -> void:
	_spawn_narrative_gate_seal()
	var settle := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	settle.tween_method(_set_shield_brace, 1.0, 0.0, 0.34)
	settle.finished.connect(_intro_settled.emit)

func _set_shield_brace(t: float) -> void:
	sprite.texture = STANCE
	sprite.frame = 24 + roundi(22 * t)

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
		march_area.position.x = 58.0 * _facing

func _physics_process(delta: float) -> void:
	if _is_dead:
		return

	_state_timer += delta
	_spin_timer = max(_spin_timer - delta, 0.0)
	_guard_timer = maxf(_guard_timer - delta, 0.0)
	_bash_timer = max(_bash_timer - delta, 0.0)
	_combat_grace_timer = max(_combat_grace_timer - delta, 0.0)

	if not is_on_floor():
		velocity.y += gravity * delta
	if _narrative_intro_active:
		velocity.x = 0.0
		move_and_slide()
		return

	# 二阶段：hp < 40% 护盾破碎，进入狂暴
	if not _phase2 and state in [State.MARCH, State.RECOVERY, State.HURT] and float(hp) / float(max_hp) < 0.4:
		_enter_phase2()

	match state:
		State.MARCH:
			_do_march(delta)

		State.PEEL:
			var step := smoothstep(0.03,0.38,_state_timer)
			velocity.x = (lerpf(_retreat_from,_retreat_to,step)-global_position.x)/delta
			if _state_timer >= 0.43:
				_change_state(State.MARCH)
		State.GALE_WINDUP:
			velocity.x = move_toward(velocity.x,0,1200*delta)
			_gale.gather(global_position,_facing,smoothstep(0.12,GALE_DRAW,_state_timer))
			if _state_timer >= GALE_DRAW:
				_last_attack = "gale"
				_gale.release(_player, arena_max_x if _facing>0 else arena_min_x)
				_bash_timer = shield_bash_cooldown
				_change_state(State.GALE_CAST)
		State.GALE_CAST:
			velocity.x = -_facing*96*(1.0-smoothstep(0,0.26,_state_timer))
			if _state_timer >= 0.27:
				_recovery_duration = 0.76
				_change_state(State.RECOVERY)
		State.SPIN_WINDUP:
			velocity.x = 0.0
			if _telegraph != null:
				_telegraph.gather(Vector2(0, 28), _state_timer / SPIN_TELL)
			if _state_timer >= SPIN_TELL:
				_attack_hit_done = false
				_last_attack = "spin"
				_change_state(State.SPINNING)

		State.SPINNING:
			spin_area.monitoring = _state_timer >= 0.04 and _state_timer < 0.29
			var target := lerpf(_spin_from,_spin_to,smoothstep(0,0.32,_state_timer))
			velocity.x = (target-global_position.x)/delta
			if _state_timer >= 0.32:
				spin_area.monitoring = false
				_spin_timer = spin_cooldown
				_recovery_duration = 0.65
				_change_state(State.RECOVERY)

		State.GUARD:
			var load := smoothstep(0.04, GUARD_TIME, _state_timer)
			velocity.x = (lerpf(_brace_from, _brace_to, load) - global_position.x) / delta
			_telegraph.gather(Vector2(0, 28), _state_timer / GUARD_TIME)
			if _state_timer >= GUARD_TIME:
				_change_state(State.GLIDE)
		State.GLIDE:
			var slide := smoothstep(0, GLIDE_TIME, _state_timer)
			velocity.x = (lerpf(_brace_to, _glide_to, slide) - global_position.x) / delta
			_telegraph.wake(Vector2(0, 28), _facing, _state_timer / GLIDE_TIME)
			if _state_timer >= GLIDE_TIME:
				_attack_hit_done = false
				_last_attack = "point"
				_change_state(State.RIPOSTE)
		State.RIPOSTE:
			velocity.x = 0.0
			if _state_timer >= 0.128 and _state_timer <= 0.22:
				_hit_player_in_box(137.0, 63.0, riposte_damage, "冻结守卫回锋")
			if _state_timer >= POINT_TIME:
				_guard_timer = guard_cooldown
				_recovery_duration = 0.66 if _attack_hit_done else 0.84
				_change_state(State.RECOVERY)

		State.BASH_WINDUP:
			velocity.x = 0.0
			if _telegraph != null:
				_telegraph.gather(Vector2(0, 28), _state_timer / BASH_TELL)
			if _state_timer >= BASH_TELL:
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

	var before := global_position.x
	move_and_slide()
	if state == State.MARCH:
		_stride = fposmod(_stride + (global_position.x - before) * _facing / 151.0, 1.0)
	var hit_arena_edge := _clamp_to_arena()
	if hit_arena_edge:
		if state == State.BASHING:
			_bash_timer = shield_bash_cooldown
			_recovery_duration = 0.60
			_change_state(State.RECOVERY)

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
			brace = 0.095*smoothstep(0.0,SPIN_TELL,_state_timer)
		State.SPINNING:
			brace = 0.095*(1.0-smoothstep(0,0.12,_state_timer))
			drive = 0.12*sin(PI*clampf(_state_timer/0.32,0,1))
		State.GUARD:
			drive = -0.04 * smoothstep(0, GUARD_TIME, _state_timer)
		State.GLIDE:
			drive = 0.055 * sin(PI * clampf(_state_timer / GLIDE_TIME, 0, 1))
		State.RIPOSTE:
			drive = 0.055 * smoothstep(0.04, 0.18, _state_timer)
	var kick := _reaction.step(delta)
	_ANIMATION_TIMELINE.plant_pose(sprite,$CollisionShape2D,217,_GENERATED_SPRITE_SCALE,
		_facing*(drive-brace) + kick,brace + 0.32 * absf(kick),delta)

var _phase2_stagger_time: float = 2.0  # 护盾破碎硬直时间

func _do_march(delta: float) -> void:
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
	var pace := march_speed * (1.25 if _phase2 else 1.0)
	var drift := _COMBAT_RULES.get_spacing_velocity(dir*x_dist, 110, 166, pace, pace*0.9)
	if x_dist > 286: drift *= 2.15
	velocity.x = move_toward(velocity.x, drift, 1090.0 * delta)

	march_area.monitoring = false
	var candidates: Array[String] = []
	# A rider punishing the same shoulder makes her reset the distance.
	var clearance := global_position.x-arena_min_x if _facing > 0 else arena_max_x-global_position.x
	if _footwork_ready and x_dist < 160 and y_dist < 84 and clearance > 170:
		_change_state(State.PEEL)
		return
	if _bash_timer <= 0.0 and y_dist <= 84.0:
		if _phase2 and x_dist >= 85 and x_dist <= 522:
			candidates.append("gale")
		elif not _phase2 and x_dist >= 84 and x_dist <= 188:
			candidates.append("bash")
	if _spin_timer <= 0.0 and x_dist <= minf(spin_range,246 if _phase2 else 184) and y_dist <= 96.0:
		candidates.append("spin")
	if _guard_timer <= 0.0 and x_dist <= glide_range and y_dist <= 100:
		candidates.append("point")
	# Two replies should be available after a long exchange. Vary the answer
	# to repeated cross-ups without changing an already committed strike.
	var reply := ""
	if _phase2 and (_crossed or x_dist > 195):
		reply = "gale"
	elif (_crossed and _replies < 2) or x_dist < 100:
		reply = "spin"
	elif x_dist > 222 or _player.velocity.x*dir > 85:
		reply = "point"
	elif _player.velocity.x*dir < -96 or _replies >= 2:
		reply = "bash"
	var selected_attack := _COMBAT_RULES.choose_attack(candidates, _last_attack, _attack_cycle, reply)
	if selected_attack.is_empty():
		return
	_attack_cycle += 1
	_attack_hit_done = false
	match selected_attack:
		"gale": _change_state(State.GALE_WINDUP)
		"bash": _change_state(State.BASH_WINDUP)
		"spin": _change_state(State.SPIN_WINDUP)
		"point": _change_state(State.GUARD)

func _enter_phase2() -> void:
	spin_area.monitoring = false
	_phase2 = true
	add_to_group(SoundManager.SECOND_PHASE_GROUP)
	_shield_broken = true
	march_speed = 98.0
	spin_cooldown = 2.25
	guard_cooldown = 2.08
	shield_bash_speed = 240.0
	shield_bash_cooldown = 3.35
	_spin_timer = minf(_spin_timer, 0.65)
	_guard_timer = minf(_guard_timer, 0.95)
	_bash_timer = minf(_bash_timer, 0.45)
	_change_state(State.STAGGER)  # 护盾破碎，先硬直 2 秒

func _apply_detect_range() -> void:
	if detect_collision != null and detect_collision.shape is CircleShape2D:
		(detect_collision.shape as CircleShape2D).radius = detect_range

func get_phase_attack_set() -> Array[String]:
	return ["gale" if _phase2 else "bash", "spin", "point"]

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
func take_damage(amount: int, hit_pos: Vector2 = Vector2.ZERO) -> bool:
	if _is_dead:
		return false

	var actual: int = amount

	var from_x: float = hit_pos.x
	if hit_pos == Vector2.ZERO and is_instance_valid(_player): from_x = _player.global_position.x
	var in_front := (from_x-global_position.x)*_facing > 0
	if not _shield_broken and state in [State.MARCH, State.GUARD] and in_front:
		actual = maxi(1, roundi(amount * (0.15 if state == State.GUARD else 0.30)))
		if state == State.GUARD:
			_deflected = true
		elif state == State.MARCH and _guard_timer <= 0 and _combat_grace_timer <= 0:
			_change_state(State.GUARD)
	elif state == State.GUARD and not in_front:
		_guard_timer = guard_cooldown
		_change_state(State.STAGGER)
	_reaction.kick(global_position.x - from_x, 0.024 if actual < amount else (0.12 if counter_open else 0.066))
	var answered := actual > 0 and counter_open
	if answered:
		counter_open = false
		if state == State.RECOVERY:
			# One bonus per opening. Frontal mashing cannot earn a back counter.
			if _crossed and not in_front:
				actual = roundi(actual*1.8)
			_replies += 1
			if _replies >= (2 if _phase2 else 3):
				_replies = 0
				_footwork_ready = true
		GameManager.on_boss_hit()

	hp -= actual
	if hp <= 0:
		_die()
		return answered

	# 护盾中弹闪白，背刺或破盾后才产生硬直
	if sprite:
		var tween := create_tween()
		tween.tween_property(sprite, "modulate", Color(2, 2, 2), 0.05)
		tween.tween_property(sprite, "modulate", Color(1, 1, 1), 0.1)

	if (_shield_broken or actual == amount) and state == State.MARCH:
		var dir: float = sign(global_position.x - (hit_pos.x if hit_pos != Vector2.ZERO else global_position.x - 1.0))
		velocity.x = dir * 100.0
		_change_state(State.HURT)
	return answered

func _die() -> void:
	_is_dead = true
	_gale.cancel()
	_change_state(State.DEAD)
	march_area.set_deferred("monitoring", false)
	spin_area.set_deferred("monitoring", false)
	if _telegraph != null:
		_telegraph.hide_warning()
	GameManager.gain_exp(exp_reward)
	GameManager.award_keeper_gold(56, get_parent(), global_position)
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
	var reward := _BOSS_REWARD_PICKUP_SCENE.instantiate()
	parent_node.add_child(reward)
	reward.launch(EquipmentManager.Slot.GOGGLES, global_position + Vector2.UP * 14)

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

func take_posture_damage(_amount: int, _hit_pos: Vector2 = Vector2.ZERO) -> bool:
	if _is_dead or state in [State.GLIDE, State.STAGGER]:
		return false
	march_area.set_deferred("monitoring", false)
	spin_area.set_deferred("monitoring", false)
	_change_state(State.STAGGER)
	return true
