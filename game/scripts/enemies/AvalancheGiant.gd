extends CharacterBody2D

const _PLACEHOLDER_VISUALS := preload("res://scripts/systems/BossPlaceholderVisuals.gd")
const _BOSS_ATTACK_TELEGRAPH := preload("res://scripts/systems/BossAttackTelegraph.gd")
const _COMBAT_RULES := preload("res://scripts/systems/EnemyCombatRules.gd")
const _ANIMATION_TIMELINE := preload("res://scripts/systems/EnemyAnimationTimeline.gd")
const _GENERATED_SHEET_PATH := "res://assets/generated/animation/chain_engine.webp"
const POSES := preload("res://scripts/systems/KeeperPoses.gd")
const _GENERATED_SPRITE_SCALE := Vector2(0.91, 0.91)

signal defeated

@export var max_hp: int = 1490
@export var punch_damage: int = 37
@export var slam_damage: int = 55
@export var avalanche_damage: int = 33
@export var move_speed: float = 114.0
@export var gravity: float = 980.0
@export var detect_range: float = 720.0
@export var melee_range: float = 72.0
@export var slam_range: float = 220.0
@export var avalanche_range: float = 360.0
@export var slam_cooldown: float = 3.8
@export var avalanche_cooldown: float = 3.8
@export var exp_reward: int = 620
@export var gold_reward: int = 220
@export var sweep_damage: int = 33
@export var sweep_cooldown: float = 4.2
@export var rush_damage: int = 40
@export var rush_speed: float = 300.0
@export var rush_range: float = 520.0
@export var rush_cooldown: float = 3.9
@export var quake_damage: int = 26
@export var stagger_lockout: float = 0.75
@export var slam_air_track_speed: float = 178.0
@export var slam_air_accel: float = 540.0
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
var _rush_hit_done: bool = false
var _slam_mark := Vector2.ZERO
var _enrage_quake_done: bool = false
var _using_generated_sheet: bool = false
var _attack_hit_done := false
var _recovery_duration := 0.60
var _last_attack := ""
var _attack_cycle := 0
var _combat_grace_timer: float = 1.0
var _narrative_intro_active: bool = false
var _stamp: Node2D
const _SWEEP_TIME := 0.32
const _TENSION := 0.43
const _REEL := 0.36
const _HOME_TIP := Vector2(38,24)
const _DRAWN_TIP := Vector2(-38,-65)
const _EXTENDED_TIP := Vector2(171,15)

enum State {
	IDLE, ROAM,
	PUNCH_WINDUP, PUNCH,
	SLAM_WINDUP, SLAM_AIR, SLAM_LAND,
	AVALANCHE_CAST,
	SWEEP_WINDUP, SWEEP, TENSION, REEL,
	RUSH_WINDUP, RUSHING, RUSH_RECOVER,
	RECOVERY, ENRAGE, HURT, DEAD
}
var state: State = State.IDLE

@onready var sprite: Sprite2D = $Sprite2D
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
	preload("res://scripts/effects/EnemyLivery.gd").apply(self)
	preload("res://scripts/systems/KeeperContact.gd").install(self, Vector2(108, 154), 29)
	_telegraph = _BOSS_ATTACK_TELEGRAPH.new()
	add_child(_telegraph)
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
	var texture := load(_GENERATED_SHEET_PATH) as Texture2D
	if texture == null:
		return
	sprite.texture = texture
	sprite.hframes = 10
	sprite.vframes = 6
	sprite.frame = 0
	sprite.scale = _GENERATED_SPRITE_SCALE
	_ANIMATION_TIMELINE.align_soles(sprite, $CollisionShape2D, 217.0)
	_using_generated_sheet = true

var counter_open := false
var _step_frame := 0

func _change_state(new_state: State) -> void:
	_step_frame = sprite.frame if state == State.ROAM and sprite != null else 0
	# A stop leading straight into recovery is one opening, not two.
	const OPENINGS := [State.RECOVERY, State.RUSH_RECOVER]
	if new_state not in OPENINGS:
		counter_open = false
	elif state not in OPENINGS:
		counter_open = true
	if _telegraph != null and _telegraph.visible and not (state == State.SLAM_WINDUP and new_state == State.SLAM_AIR):
		_telegraph.hide_warning()
	state = new_state
	if state == State.SLAM_WINDUP:
		var reach := slam_air_track_speed * (1240.0/gravity)
		var dx := clampf(_player.global_position.x-global_position.x,-reach,reach) if is_instance_valid(_player) else 0.0
		_slam_mark = global_position + Vector2(dx,18)
		if arena_max_x > arena_min_x:
			_slam_mark.x = clampf(_slam_mark.x,arena_min_x,arena_max_x)
		_set_facing(dx)
	_state_timer = 0.0
	_update_visual()

func _update_visual() -> void:
	if not _using_generated_sheet or sprite == null:
		return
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
			POSES.play(sprite,[5,4],_state_timer,_TENSION)
		State.REEL:
			POSES.play(sprite,[4,3,0],_state_timer,_REEL)
		State.AVALANCHE_CAST:
			POSES.windup(sprite, [0, 3, 7], _state_timer, 0.75, _step_frame)
		State.RUSH_WINDUP:
			POSES.windup(sprite, [0, 3, 7], _state_timer, 0.45 if _phase2 else 0.55, _step_frame)
		State.RUSHING:
			POSES.play(sprite, [7, 5], _state_timer, 0.30)
		State.RUSH_RECOVER:
			POSES.play(sprite, [5, 7, 3, 0], _state_timer, 0.55)
		State.SLAM_WINDUP:
			POSES.windup(sprite, [0, 3], _state_timer, 0.60, _step_frame)
		State.SLAM_AIR:
			POSES.play(sprite,[3,8],_state_timer,0.27)
		State.SLAM_LAND:
			POSES.play(sprite, [8, 9], _state_timer, 0.18)
		State.RECOVERY:
			var recover_start := 5
			match _last_attack:
				"slam": recover_start = 9
				"avalanche", "rush": recover_start = 7
				"sweep": recover_start = 5
				"reel": recover_start = 0
			if _last_attack == "reel":
				POSES.play(sprite,[0,1,0],_state_timer,_recovery_duration)
			else:
				POSES.play(sprite, [recover_start, 3, 0], _state_timer, _recovery_duration)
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
	_change_state(State.SLAM_LAND)
	if sprite != null:
		var rest_position := sprite.position
		var rest_scale := sprite.scale
		var pull := create_tween().set_parallel(true)
		pull.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		pull.tween_property(sprite, "position", rest_position + Vector2(0.0, -7.0), 0.38)
		pull.tween_property(sprite, "scale", Vector2(rest_scale.x * 0.96, rest_scale.y * 1.05), 0.38)
		await pull.finished
		_spawn_narrative_chains()
		var strike := create_tween().set_parallel(true)
		strike.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		strike.tween_property(sprite, "position", rest_position + Vector2(0.0, 12.0), 0.16)
		strike.tween_property(sprite, "scale", Vector2(rest_scale.x * 1.06, rest_scale.y * 0.92), 0.16)
		await strike.finished
		var settle := create_tween().set_parallel(true)
		settle.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		settle.tween_property(sprite, "position", rest_position, 0.34)
		settle.tween_property(sprite, "scale", rest_scale, 0.34)
		await settle.finished
	_combat_grace_timer = maxf(_combat_grace_timer, 1.35)
	_recovery_duration = 0.80
	_narrative_intro_active = false
	_change_state(State.RECOVERY)

func _spawn_narrative_chains() -> void:
	if has_node("NarrativeChains"):
		return
	var chains := Node2D.new()
	chains.name = "NarrativeChains"
	chains.z_index = -1
	add_child(chains)
	for side in [-1.0, 1.0]:
		var chain := Line2D.new()
		chain.width = 5.0
		chain.default_color = Color(0.34, 0.60, 0.78, 0.84)
		chain.points = PackedVector2Array([
			Vector2(side * 34.0, 4.0),
			Vector2(side * 66.0, 18.0),
			Vector2(side * 92.0, 10.0),
			Vector2(side * 126.0, 30.0),
		])
		chains.add_child(chain)

func _set_facing(dir: float) -> void:
	if is_zero_approx(dir):
		return
	_facing = signf(dir)
	if sprite != null:
		sprite.flip_h = _facing < 0.0
	if punch_area != null:
		punch_area.position.x = 42.0 * _facing
	if avalanche_area != null:
		avalanche_area.position.x = 110.0 * _facing

func _physics_process(delta: float) -> void:
	if _is_dead:
		return

	_state_timer += delta
	_slam_timer = max(_slam_timer - delta, 0.0)
	_avalanche_timer = max(_avalanche_timer - delta, 0.0)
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

	if not _phase2 and float(hp) / float(max_hp) <= 0.45:
		_enter_phase2()

	match state:
		State.IDLE:
			velocity.x = 0.0
			if is_instance_valid(_player):
				_change_state(State.ROAM)
		State.ROAM:
			_do_roam(delta)
		State.PUNCH_WINDUP:
			velocity.x = 0.0
			if _telegraph != null:
				_telegraph.show_forward(_facing, 118.0, "", -30.0)
			if _state_timer >= 0.4:
				punch_area.monitoring = true
				_attack_hit_done = false
				_last_attack = "punch"
				_change_state(State.PUNCH)
		State.PUNCH:
			velocity.x = 0.0
			if _state_timer >= 0.18:
				punch_area.monitoring = false
				_recovery_duration = 0.55
				_change_state(State.RECOVERY)
		State.SLAM_WINDUP:
			velocity.x = 0.0
			_show_landing_mark()
			if _state_timer >= 0.6:
				velocity.x = (_slam_mark.x-global_position.x) / (1240.0/gravity)
				velocity.y = -620.0
				_change_state(State.SLAM_AIR)
		State.SLAM_AIR:
			_show_landing_mark()
			if (_slam_mark.x-global_position.x)*velocity.x <= 0.0:
				velocity.x = 0.0
			if _state_timer > 0.12 and is_on_floor():
				slam_area.monitoring = true
				_attack_hit_done = false
				_last_attack = "slam"
				_change_state(State.SLAM_LAND)
		State.SLAM_LAND:
			velocity.x = 0.0
			if _state_timer >= 0.28:
				slam_area.monitoring = false
				_slam_timer = slam_cooldown
				_recovery_duration = 0.65
				_change_state(State.RECOVERY)
		State.AVALANCHE_CAST:
			velocity.x = 0.0
			if _telegraph != null and _state_timer < 0.75:
				_telegraph.show_forward(_facing, 230.0, "", -22.0)
			elif _telegraph != null and _telegraph.visible:
				_telegraph.hide_warning()
			avalanche_area.monitoring = _state_timer >= 0.75 and _state_timer < 0.82

			if _state_timer >= 1.05:
				avalanche_area.monitoring = false
				_avalanche_timer = avalanche_cooldown
				_recovery_duration = 0.70
				_change_state(State.RECOVERY)
		State.SWEEP_WINDUP:
			velocity.x = 0.0
			if _telegraph != null:
				_telegraph.show_forward(_facing, 188.0, "", -20.0)
			if _state_timer >= 0.46:
				_attack_hit_done = false
				_last_attack = "sweep"
				_sweep_timer = sweep_cooldown
				_change_state(State.SWEEP)
		State.SWEEP:
			velocity.x = _facing * 76.0 * sin(PI*clampf(_state_timer/_SWEEP_TIME,0,1))
			_sweep_contact(delta)
			if _state_timer >= _SWEEP_TIME:
				_change_state(State.TENSION)
		State.TENSION:
			velocity.x = 0
			if _telegraph:
				_telegraph.show_snow_print(Vector2(_facing*105,44),73,_state_timer/_TENSION)
			if _state_timer >= _TENSION:
				_attack_hit_done = false
				_last_attack = "reel"
				_change_state(State.REEL)
				SoundManager.play_enemy_action(self,SoundManager.Action.HEAVY)
		State.REEL:
			velocity.x = 0
			_sweep_contact(delta)
			if _state_timer >= _REEL:
				_recovery_duration = 0.55
				_change_state(State.RECOVERY)
		State.RUSH_WINDUP:
			velocity.x = 0.0
			if _telegraph != null:
				_telegraph.show_forward(_facing, 330.0, "", -18.0)
			var windup_time := 0.45 if _phase2 else 0.55
			if _state_timer >= windup_time:
				_rush_hit_done = false
				_last_attack = "rush"
				velocity.x = 0.0
				_change_state(State.RUSHING)
		State.RUSHING:
			var duration := 0.48 if _phase2 else 0.58
			var drive := smoothstep(0,0.10,_state_timer)*(1-smoothstep(duration-0.16,duration,_state_timer))
			velocity.x = _facing*rush_speed*drive*(1.38 if _phase2 else 1.2)
			if not _rush_hit_done and _state_timer >= 0.095 and _state_timer <= 0.30:
				_rush_hit_done = _hit_player_in_box(132.0, 70.0, rush_damage, "雪崩巨人冰峰冲撞")
			if is_on_wall() or _state_timer >= (0.48 if _phase2 else 0.58):
				velocity.x = 0.0
				_change_state(State.RUSH_RECOVER)
		State.RUSH_RECOVER:
			_reposition_during_recovery(delta, 0.55, 158.0, move_speed * 0.82)
			if _state_timer >= 0.55:
				_rush_timer = rush_cooldown * (0.78 if _phase2 else 1.0)
				_change_state(State.ROAM)
		State.RECOVERY:
			_reposition_during_recovery(delta, _recovery_duration, 150.0, move_speed * 0.76)
			if _state_timer >= _recovery_duration:
				_change_state(State.ROAM)
		State.ENRAGE:
			velocity.x = 0.0
			if _telegraph != null:
				_telegraph.show_zone(340.0, "", 8.0)
			if _state_timer >= 1.05 and not _enrage_quake_done:
				_enrage_quake_done = true
				_hit_player_in_radius(185.0, 80.0, quake_damage, "雪崩巨人山崩震击")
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
		elif state == State.SLAM_AIR:
			velocity.x = 0.0

	_update_visual()
	_pose_load(delta)
	_stamp.queue_redraw()

func _swing(t: float) -> Vector2:
	var u := smoothstep(0,1,clampf(t,0,1))
	return _DRAWN_TIP.bezier_interpolate(Vector2(31,-87),Vector2(157,-29),_EXTENDED_TIP,u)

func _sweep_contact(dt: float) -> void:
	if _attack_hit_done or not is_instance_valid(_player):
		return
	var local := to_local(_player.global_position)*Vector2(_facing,1)
	var now := _stamp_tip()
	var before := _reel_tip(_state_timer-dt) if state == State.REEL else _swing((_state_timer-dt)/_SWEEP_TIME)
	var nearest := Geometry2D.get_closest_point_to_segment(local,before,now)
	if local.x>=0 and local.distance_to(nearest)<34:
		_attack_hit_done = true
		_player.take_damage(sweep_damage, global_position, "第三锁链锤", RiderImpact.HEAVY)

func _reel_tip(age: float) -> Vector2:
	return _EXTENDED_TIP.bezier_interpolate(Vector2(146,41),Vector2(70,38),_HOME_TIP,smoothstep(0,_REEL,age))

func _stamp_tip() -> Vector2:
	match state:
		State.SWEEP_WINDUP: return _HOME_TIP.lerp(_DRAWN_TIP,smoothstep(0,0.46,_state_timer))
		State.SWEEP: return _swing(_state_timer/_SWEEP_TIME)
		State.TENSION: return _EXTENDED_TIP
		State.REEL: return _reel_tip(_state_timer)
		State.RECOVERY:
			if _last_attack=="sweep":
				return _EXTENDED_TIP.lerp(_HOME_TIP,smoothstep(0,_recovery_duration,_state_timer))
		State.SLAM_WINDUP: return _HOME_TIP+Vector2(-12,-19)*smoothstep(0,0.6,_state_timer)
		State.SLAM_AIR: return _HOME_TIP+Vector2(-12,-19)+Vector2(0,12)*clampf(_state_timer*1.5,0,1)
	return _HOME_TIP+Vector2(0,1.8*sin(_state_timer*6))*minf(1,absf(velocity.x)/60)

func _draw_stamp() -> void:
	var c := _stamp
	var tip := _stamp_tip()
	c.draw_set_transform(Vector2.ZERO,0,Vector2(_facing,1))
	var hand := Vector2(18,-8)
	var bend := (hand+tip)*0.5+Vector2(0,clampf(24.0-tip.distance_to(hand)*0.1,4,22))
	var links := maxi(3,ceili(tip.distance_to(hand)/10.0))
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
	var shell := PackedVector2Array([Vector2(-16,-8),Vector2(-8,-16),Vector2(9,-15),Vector2(18,-4),Vector2(14,12),Vector2(-6,17),Vector2(-18,6)])
	for i in shell.size(): shell[i] += tip
	c.draw_colored_polygon(shell,Color("#516d78"))
	for facet in [[0,1,2,Color("#bdd1d0")],[0,2,6,Color("#849da6")],[2,3,4,Color("#405b68")],[4,5,6,Color("#2c4550")]]:
		c.draw_colored_polygon(PackedVector2Array([shell[facet[0]],shell[facet[1]],shell[facet[2]]]),facet[3])
	c.draw_polyline(shell+PackedVector2Array([shell[0]]),Color("#a4896c"),2,true)
	for corner in [0,2,4,5]:
		c.draw_circle(shell[corner].lerp(tip,0.23),1.5,Color("#dbd4bc"),true,-1,true)
	for x in [-6,0,6]:
		c.draw_line(tip+Vector2(x+1,-6),tip+Vector2(x-2,7),Color("#ffba7e") if _phase2 else Color("#a5e6e6"),2.4,true)

func _pose_load(dt: float) -> void:
	var tilt := 0.0
	var squash := 0.0
	match state:
		State.HURT:
			squash = 0.065 * (1.0 - smoothstep(0.03, 0.18, _state_timer))
			tilt = -squash * 1.65
		State.SLAM_WINDUP,State.SWEEP_WINDUP:
			squash = 0.095*smoothstep(0,0.44,_state_timer)
			tilt = -squash
		State.SWEEP: tilt = lerpf(-0.09,0.13,smoothstep(0,_SWEEP_TIME,_state_timer))
		State.TENSION:
			tilt = 0.13
			squash = 0.1*smoothstep(0,_TENSION,_state_timer)
		State.REEL:
			tilt = lerpf(0.13,-0.06,smoothstep(0,_REEL,_state_timer))
			squash = 0.1*(1.0-smoothstep(0,_REEL,_state_timer))
		State.RUSH_WINDUP: squash = 0.08*smoothstep(0,0.42,_state_timer)
		State.RUSHING: tilt = 0.12*clampf(absf(velocity.x)/rush_speed,0,1)
		State.SLAM_AIR: squash = -0.045
		State.SLAM_LAND: squash = 0.12*(1-smoothstep(0,0.28,_state_timer))
		State.ROAM: tilt = 0.032*clampf(absf(velocity.x)/move_speed,0,1)
	var ease := 1.0-exp(-22*dt)
	sprite.rotation = lerp_angle(sprite.rotation,_facing*tilt,ease)
	sprite.scale = sprite.scale.lerp(_GENERATED_SPRITE_SCALE*Vector2(1+squash*0.44,1-squash),ease)
	var boot := Vector2(0,(sprite.get_rect().position.y+217.0)*sprite.scale.y)
	sprite.position = Vector2.DOWN*46-boot.rotated(sprite.rotation)

func _show_landing_mark() -> void:
	if _telegraph != null:
		var impact := $SlamArea/SlamCollision.shape as CircleShape2D
		_telegraph.show_zone(impact.radius*2)
		_telegraph.global_position = _slam_mark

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
	if x_dist <= melee_range and y_dist <= 64.0:
		candidates.append("punch")
	if _phase2:
		if _sweep_timer <= 0.0 and x_dist >= 96.0 and x_dist <= 188.0 and y_dist <= 70.0:
			candidates.append("sweep")
		if _rush_timer <= 0.0 and x_dist >= 160.0 and x_dist <= rush_range and y_dist <= 96.0:
			candidates.append("rush")
	else:
		if _slam_timer <= 0.0 and dist <= slam_range:
			candidates.append("slam")
		if _avalanche_timer <= 0.0 and dist <= avalanche_range:
			candidates.append("avalanche")
	var reply := "sweep" if _phase2 and _last_attack == "rush" else ""
	var selected_attack := _COMBAT_RULES.choose_attack(candidates, _last_attack, _attack_cycle, reply)
	if not selected_attack.is_empty():
		_attack_cycle += 1
		match selected_attack:
			"punch": _change_state(State.PUNCH_WINDUP)
			"sweep": _change_state(State.SWEEP_WINDUP)
			"rush": _change_state(State.RUSH_WINDUP)
			"slam": _change_state(State.SLAM_WINDUP)
			"avalanche":
				_attack_hit_done = false
				_last_attack = "avalanche"
				_change_state(State.AVALANCHE_CAST)
		return
	if is_on_wall() and is_on_floor():
		velocity.y = -360.0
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
	if _state_timer > duration * 0.90 and absf(delta_x) > 12.0:
		_set_facing(delta_x)
	velocity.x = _COMBAT_RULES.get_recovery_velocity(
		velocity.x, delta_x, _state_timer, duration, distance, speed, delta
	)

func _enter_phase2() -> void:
	_phase2 = true
	add_to_group(SoundManager.SECOND_PHASE_GROUP)
	slam_cooldown = 3.5
	avalanche_cooldown = 2.8
	sweep_cooldown = 3.4
	rush_cooldown = 4.4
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
		return ["punch", "sweep", "rush"]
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

func take_damage(amount: int, hit_pos: Vector2 = Vector2.ZERO) -> void:
	if _is_dead:
		return
	if amount > 0 and counter_open:
		counter_open = false
		GameManager.on_boss_hit()
	hp -= amount
	if hp <= 0:
		_die()
		return
	_flash_body(Color(2.0, 2.0, 2.0, 1.0), 0.05, 0.12)
	if _should_stagger_from_hit():
		var dir: float = sign(global_position.x - (hit_pos.x if hit_pos != Vector2.ZERO else global_position.x - 1.0))
		velocity.x = dir * (64.0 if _phase2 else 90.0)
		_stagger_lockout_timer = stagger_lockout * (0.65 if _phase2 else 1.0)
		_change_state(State.HURT)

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
	_is_dead = true
	_change_state(State.DEAD)
	punch_area.monitoring = false
	slam_area.monitoring = false
	avalanche_area.monitoring = false
	if _telegraph != null:
		_telegraph.hide_warning()
	GameManager.set_story_flag("boss3_defeated", true)
	GameManager.gain_exp(exp_reward)
	GameManager.award_keeper_gold(gold_reward, get_parent(), global_position)
	GameManager.evolve()
	defeated.emit()
	GameManager.on_enemy_killed()
	var tween: Tween = create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 1.0)
	tween.tween_callback(queue_free)

func _on_detect_area_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_player = body
		if state == State.IDLE:
			_change_state(State.ROAM)

func _on_detect_area_body_exited(body: Node) -> void:
	if body == _player and not _COMBAT_RULES.in_live_court(self, body):
		_player = null
		_change_state(State.IDLE)

func _on_punch_area_body_entered(body: Node) -> void:
	if state == State.PUNCH and not _attack_hit_done and body.has_method("take_damage"):
		_attack_hit_done = true
		body.take_damage(punch_damage, global_position, "雪崩巨人重拳", RiderImpact.HEAVY)

func _on_slam_area_body_entered(body: Node) -> void:
	if state == State.SLAM_LAND and not _attack_hit_done and body.has_method("take_damage"):
		_attack_hit_done = true
		body.take_damage(slam_damage, global_position, "雪崩巨人践踏", RiderImpact.HEAVY)

func _on_avalanche_area_body_entered(body: Node) -> void:
	if state == State.AVALANCHE_CAST and _state_timer >= 0.75 and _state_timer < 0.82 \
			and not _attack_hit_done and body.has_method("take_damage"):
		_attack_hit_done = true
		body.take_damage(avalanche_damage, global_position, "雪崩巨人雪崩冲击", RiderImpact.HEAVY)

func take_posture_damage(_amount: int, hit_pos: Vector2 = Vector2.ZERO) -> void:
	if _is_dead or state in [State.SLAM_AIR, State.ENRAGE, State.RECOVERY, State.RUSH_RECOVER]:
		return
	var dir: float = sign(global_position.x - (hit_pos.x if hit_pos != Vector2.ZERO else global_position.x - 1.0))
	velocity.x = dir * 70.0
	_stagger_lockout_timer = stagger_lockout
	_change_state(State.HURT)
