extends CharacterBody2D

const Thaw := preload("res://scripts/effects/KeeperThaw.gd")
# The old wind gate captain still owns the bronze shield. The staff, not the
# shield, sets the rhythm now. Keep the scene ID for maps, retries and saves.
const Reward := preload("res://scenes/systems/BossRewardPickup.tscn")
const Rules := preload("res://scripts/systems/EnemyCombatRules.gd")
const Timeline := preload("res://scripts/systems/EnemyAnimationTimeline.gd")
const Poses := preload("res://scripts/systems/KeeperPoses.gd")
const Pivot := preload("res://scripts/effects/VaultPivot.gd")
const Step := preload("res://scripts/effects/FrostStep.gd")
const Imprint := preload("res://scripts/effects/KeeperImprint.gd")
const Ice := preload("res://scenes/enemies/IceBall.tscn")
const Motion := preload("res://assets/generated/animation/wind_sorcerer_motion.webp")
const Forms := preload("res://scripts/enemies/WhiteNightWeather.gd")
const SCALE := Vector2(1.21,1.21)
const SOLE := 217.0
const FLOOR_Y := 28.0
const GALE_DRAW := 0.72
const BRACE := 0.39
const PLATE_UP := 0.26
const RECOIL := 0.14
const WARD := 0.88
const UNFOLD := 0.28
const VEIL_TIME := 0.94
const LIFT := 0.78
const GATHER := 0.84
const THAW := 0.46
const RISE := 0.19

enum State {
	MARCH, GUARD, VEIL, FROST_DRAW, FROST_BREAK, BLIZZARD, VOLLEY,
	GALE_WINDUP, GALE_CAST, RECOVERY, STAGGER, HURT, DEAD
}

signal defeated

@export var max_hp := 1030
@export var march_speed := 112.0
@export var gravity := 980.0
@export var exp_reward := 620
@export var arena_min_x := 0.0
@export var arena_max_x := 0.0
@export var frost_damage := 42
@export var shard_damage := 32

@onready var sprite: Sprite2D = $Sprite2D
@onready var _gale := preload("res://scripts/enemies/WardenGale.gd").new()
@onready var _pivot := Pivot.new(Pivot.Kind.WARDEN)
@onready var _telegraph := BossAttackTelegraph.new()

var hp: int
var state := State.MARCH
var counter_open := false
var _player: CharacterBody2D
var _is_dead := false
var _narrative_intro_active := false
var _combat_grace_timer := 1.0
var _phase2 := false
var _facing := 1.0
var _state_timer := 0.0
var _recovery_duration := 0.75
var _step_frame := 0
var _stride := 0.0
var _reaction := Timeline.Recoil.new()
var _last_attack := ""
var _cycle := 0
var _guard_timer := 0.0
var _blink_timer := 0.0
var _casts_here := 0
var _crossings := 0
var _deflected := false
var _bind_at := 0.0
var _previous_state := State.MARCH
var _veil_from := Vector2.ZERO
var _veil_to := Vector2.ZERO
var _pillars: Array[float] = []
var _struck := false
var _aim := Vector2.RIGHT
var _shards: Array[Node2D] = []
var _stun := 0.0
var _flash := 0.0


func _ready() -> void:
	hp = max_hp
	add_to_group("enemy")
	collision_layer = 4
	sprite.texture = Motion
	sprite.hframes = 12
	sprite.vframes = 8
	sprite.scale = SCALE
	Timeline.align_soles(sprite,$CollisionShape2D,SOLE)
	sprite.add_child(_pivot)
	add_child(_gale)
	add_child(_telegraph)
	preload("res://scripts/effects/EnemyLivery.gd").apply(self)
	preload("res://scripts/systems/KeeperContact.gd").install(self,Vector2(74,128),24)


func _change_state(next: State) -> void:
	_step_frame = sprite.frame if state == State.MARCH else 0
	_previous_state = state
	if state == State.GALE_WINDUP and next != State.GALE_CAST:
		_gale.cancel()
	if state == State.VEIL:
		sprite.modulate.a = 1.0
	if next == State.MARCH:
		_stride = 0.0
	if next in [State.RECOVERY,State.STAGGER]:
		if state not in [State.RECOVERY,State.STAGGER]:
			counter_open = true
	else:
		counter_open = false
	if next in [State.HURT,State.STAGGER,State.DEAD]:
		_pivot.turn(sprite,false,SOLE,0)
	if next == State.GUARD:
		_deflected = false
		_guard_timer = 4.6
	if next == State.FROST_DRAW:
		_mark_frost()
	if next == State.BLIZZARD:
		var aim := _player.global_position - _release_point() if is_instance_valid(_player) else Vector2(_facing,0)
		_aim = Vector2(_facing,clampf(aim.y/maxf(82,absf(aim.x)), -0.32,0.045)).normalized()
	_telegraph.hide_warning()
	state = next
	_state_timer = 0.0
	_update_visual()
	queue_redraw()


func play_narrative_intro_pose() -> void:
	if _is_dead or _narrative_intro_active: return
	_narrative_intro_active = true
	velocity.x = 0
	_set_facing(_player.position.x-position.x if is_instance_valid(_player) else -1.0)
	_pivot.turn(sprite,false,SOLE,0)
	_raise_seal()


func _finish_intro() -> void:
	_narrative_intro_active = false
	_combat_grace_timer = 1.35
	_recover(0.75)
	counter_open = false


func _raise_seal() -> void:
	var entry := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	entry.tween_method(_lift_seal,0.0,1.0,0.42)
	entry.tween_callback(_stamp)
	entry.tween_method(_lift_seal,1.0,0.0,0.34)
	entry.finished.connect(_finish_intro)


func _lift_seal(t: float) -> void:
	Poses.quarter(sprite,"king",[0,3,6,8],smoothstep(0,1,t))


func _stamp() -> void:
	Imprint.place(self, Imprint.Kind.LOCK, Vector2(76*_facing,-12))


func _set_facing(dir: float) -> void:
	if is_zero_approx(dir): return
	_facing = signf(dir)
	sprite.flip_h = _facing < 0.0


func _release_point() -> Vector2:
	# Bring the middle shard down to sword height before the fan opens.
	return global_position + Vector2(_facing*39,-9)


func _recover(seconds: float) -> void:
	velocity.x = 0.0
	_recovery_duration = seconds
	_change_state(State.RECOVERY)


func _stagger(seconds: float) -> void:
	_stun = seconds
	_gale.cancel()
	_clear_shards()
	_change_state(State.STAGGER)


func _enter_phase2() -> void:
	Thaw.recognition(self, Thaw.Keeper.HERZEN)
	_phase2 = true
	add_to_group(SoundManager.SECOND_PHASE_GROUP)
	SoundManager.play_ice_strike()
	_blink_timer = 0.0
	_casts_here = 2
	_stagger(2.0)


func get_phase_attack_set() -> Array[String]:
	return ["volley","frost","gale" if _phase2 else "ward"]


func _do_march(delta: float) -> void:
	if _combat_grace_timer > 0 or not is_instance_valid(_player):
		velocity.x = 0
		return
	var gap := _player.global_position - global_position
	var dx := absf(gap.x)
	if dx > 14: _set_facing(gap.x)
	var pace := march_speed * (1.45 if dx > 440 else 1.0)
	var walk := Rules.get_spacing_velocity(gap.x,175,264,pace,pace*0.76)
	velocity.x = move_toward(velocity.x,walk,920*delta)
	if _state_timer < (0.27 if _phase2 else 0.39): return
	if _blink_timer <= 0 and (dx > 570 or _casts_here >= 2):
		if _open_veil(): return
	var options: Array[String] = []
	if dx < 315 and absf(gap.y)<184: options.append("frost")
	if dx > 95 and dx < 568: options.append("volley")
	if not _phase2 and dx < 210 and _guard_timer <= 0: options.append("ward")
	if _phase2 and dx >= 85 and dx <= 531: options.append("gale")
	# A closing rider should not be able to starve the staff of its ranged moves.
	var preference := "volley"
	if _casts_here == 0 and _crossings % 3 != 0:
		preference = "gale" if _phase2 and _crossings % 3 == 2 else "volley"
	elif dx < 146: preference = "ward" if not _phase2 else "frost"
	elif _phase2 and dx > 250: preference = "gale"
	elif _player.velocity.x*_facing < -120: preference = "frost"
	var move := Rules.choose_attack(options,_last_attack,_cycle,preference)
	if move.is_empty(): return
	_cycle += 1
	_casts_here += 1
	_last_attack = move
	velocity.x = 0.0
	match move:
		"volley": _change_state(State.BLIZZARD)
		"frost": _change_state(State.FROST_DRAW)
		"ward": _change_state(State.GUARD)
		"gale": _change_state(State.GALE_WINDUP)


func _open_veil() -> bool:
	if arena_max_x-arena_min_x < 510 or not is_on_floor() or not is_instance_valid(_player):
		return false
	# Resolve once, before the first flake leaves the staff. At a wall retreat
	# instead of exchanging sides with a rider wedged in the corner.
	var x := _player.global_position.x
	var reach := 284.0 if _phase2 else 328.0
	var bank := _facing
	if absf(x - global_position.x) > 540: bank *= -1.0
	# Take one long step into the nave, then a short step across the rider.
	# Repeating equal crossings would pin the entire fight against the entrance.
	var center := (arena_min_x+arena_max_x)*0.5
	if _crossings % 3 == 1:
		reach += 128.0
	elif _crossings % 3 == 2:
		reach -= 46.0
	if absf(center-x) > (arena_max_x-arena_min_x)*0.2 or (_crossings % 3 == 1 and absf(center-x)>80):
		bank = signf(center-x)
	var low := arena_min_x+92.0
	var high := arena_max_x-92.0
	var target := global_position.x
	# Validate the actual landing, including the wall margin. If the first
	# two places are occupied, retreat farther inwards instead of into a wall.
	for offset: float in [bank*reach, -bank*reach, signf(center-x)*(reach+166.0)]:
		var candidate := clampf(x+offset,low,high)
		if absf(candidate-x)>=172 and absf(candidate-global_position.x)>=132:
			target = candidate
			break
	if is_equal_approx(target,global_position.x): return false
	_veil_from = global_position
	_veil_to = Vector2(target,global_position.y)
	_blink_timer = 3.1 if _phase2 else 4.5
	_casts_here = 0
	_crossings += 1
	velocity = Vector2.ZERO
	_change_state(State.VEIL)
	SoundManager.play_enemy_action(self,SoundManager.Action.SWISH)
	return true


func _crossing() -> float:
	return smoothstep(0.09,VEIL_TIME-0.09,_state_timer)


func has_solid_body() -> bool:
	return not _is_dead and (state != State.VEIL or Step.opacity(_crossing()) >= 0.55)


func _travel() -> void:
	var t := _crossing()
	if t >= 0.5 and not is_equal_approx(global_position.x,_veil_to.x):
		global_position.x = _veil_to.x
		_set_facing(_player.global_position.x-global_position.x if is_instance_valid(_player) else -_facing)
		_pivot.turn(sprite,false,SOLE,0)
		_combat_grace_timer = 0.60
	sprite.modulate.a = Step.opacity(t)
	if _state_timer >= VEIL_TIME:
		_change_state(State.MARCH)


func _mark_frost() -> void:
	var x := _player.global_position.x if is_instance_valid(_player) else global_position.x+_facing*125.0
	var far := x + _facing*106.0
	if arena_max_x > arena_min_x:
		x = clampf(x,arena_min_x,arena_max_x)
		if far < arena_min_x or far > arena_max_x:
			far = x-_facing*106.0
	_pillars.assign([x])
	if _phase2 and absf(far-global_position.x)>70: _pillars.append(far)
	_struck = false


func _frost() -> void:
	if _struck or not is_instance_valid(_player): return
	var boots := _player.global_position
	for i in _pillars.size():
		var age := _state_timer - i*RISE
		if age < 0.06 or age > 0.26: continue
		if absf(boots.x-_pillars[i]) < 51 and boots.y > global_position.y+FLOOR_Y-104:
			_struck = true
			_player.take_damage(frost_damage,Vector2(_pillars[i],global_position.y),"赫尔岑回风冰棘",RiderImpact.HEAVY)
			return


func _volley() -> void:
	_shards = _shards.filter(is_instance_valid)
	# Fan above the low, parryable shot. Against a high jump there is room
	# for one shard below the locked aim without burying it in the floor.
	for angle in [-13.0,0.0,13.0 if _aim.y < -0.21 else -26.0]:
		var ball = Ice.instantiate()
		ball.speed = 405.0 if _phase2 else 338.0
		ball.damage = shard_damage
		get_parent().add_child(ball)
		ball.global_position = _release_point()
		ball.init(_aim.rotated(deg_to_rad(angle*_facing)))
		ball.as_wind_seal()
		ball.reply = RiderImpact.Reply.LIFT
		_shards.append(ball)
	SoundManager.play_enemy_action(self,SoundManager.Action.FROST)


func _clear_shards() -> void:
	for ball in _shards:
		if is_instance_valid(ball): ball.queue_free()
	_shards.clear()


func returned_frost() -> void:
	if has_solid_body() and state != State.STAGGER:
		_stagger(1.42)


var _posture := 0
var _break_lock := 0.0


func _physics_process(delta: float) -> void:
	_break_lock = maxf(0.0, _break_lock - delta)
	if _is_dead: return
	_state_timer += delta
	_blink_timer = maxf(0,_blink_timer-delta)
	_guard_timer = maxf(0,_guard_timer-delta)
	_combat_grace_timer = maxf(0,_combat_grace_timer-delta)
	if not is_on_floor(): velocity.y += gravity*delta
	if _narrative_intro_active:
		move_and_slide()
		return
	if not _phase2 and state != State.VEIL and hp < max_hp*0.40:
		_enter_phase2()
	match state:
		State.MARCH:
			_do_march(delta)
		State.VEIL:
			_travel()
		State.GUARD:
			# A swing into the plate sends a low wave. Slip behind it or wait
			# and the caster must lower the ward instead.
			if _state_timer >= WARD:
				if _deflected:
					_change_state(State.GALE_WINDUP)
				else:
					_recover(0.85)
		State.BLIZZARD:
			var drop := smoothstep(0.44,LIFT,_state_timer)
			var staff := Vector2(_facing*68,-101)
			_telegraph.seal(staff.lerp(_release_point()-global_position,drop),_state_timer/LIFT)
			if _state_timer >= LIFT:
				_volley()
				_change_state(State.VOLLEY)
		State.VOLLEY:
			if _state_timer >= 0.28: _recover(1.02)
		State.FROST_DRAW:
			_telegraph.gather(Vector2(0,FLOOR_Y),_state_timer/GATHER)
			if _state_timer >= GATHER:
				SoundManager.play_ice_strike()
				_change_state(State.FROST_BREAK)
		State.FROST_BREAK:
			_frost()
			if _state_timer >= THAW+(_pillars.size()-1)*RISE: _recover(0.89)
		State.GALE_WINDUP:
			var lift := UNFOLD if _previous_state == State.GUARD else 0.12
			_gale.gather(global_position,_facing,smoothstep(lift,GALE_DRAW,_state_timer))
			if _state_timer >= GALE_DRAW:
				_last_attack = "gale"
				_gale.release(_player,arena_max_x if _facing > 0 else arena_min_x)
				_change_state(State.GALE_CAST)
		State.GALE_CAST:
			velocity.x = -_facing*96*(1.0-smoothstep(0,0.26,_state_timer))
			if _state_timer >= 0.27: _recover(0.81)
		State.RECOVERY:
			if is_instance_valid(_player) and _state_timer > _recovery_duration - 0.17:
				_set_facing(_player.global_position.x-global_position.x)
			if _state_timer >= _recovery_duration: _change_state(State.MARCH)
		State.STAGGER,State.HURT:
			velocity.x = move_toward(velocity.x,0,580*delta)
			if _state_timer >= (_stun if state == State.STAGGER else 0.20):
				_change_state(State.MARCH)
	var before := global_position.x
	move_and_slide()
	if arena_max_x > arena_min_x:
		global_position.x = clampf(global_position.x,arena_min_x,arena_max_x)
	if state == State.MARCH:
		_stride = fposmod(_stride + absf(global_position.x-before)/154.0,1.0)
	_update_visual()
	_pivot.turn(sprite,state in [State.MARCH,State.RECOVERY],SOLE,delta)
	var load := 0.0
	if state == State.GUARD: load = 0.42 * smoothstep(0,BRACE,_state_timer)
	if state == State.FROST_DRAW: load = smoothstep(0,GATHER,_state_timer)
	if state == State.FROST_BREAK: load = 1.0-smoothstep(0,0.21,_state_timer)
	_flash = maxf(0,_flash-delta*9.0)
	sprite.modulate = Color(1+_flash,1+_flash,1+_flash,sprite.modulate.a)
	var kick := _reaction.step(delta)
	Timeline.plant_pose(sprite,$CollisionShape2D,SOLE,SCALE,0.07*load*_facing+kick,load*0.10 + absf(kick)*0.32,delta)
	queue_redraw()


func _update_visual() -> void:
	var t := _state_timer
	match state:
		State.MARCH:
			Poses.quarter(sprite,"king",[0,1,2,1,0],_stride)
		State.GUARD:
			if _deflected and t >= _bind_at:
				Poses.quarter(sprite,"seal",[63,64],smoothstep(_bind_at,_bind_at+RECOIL,t))
			else:
				Poses.windup(sprite,[0,60,61,62,63],t,BRACE,_step_frame,"seal")
		State.VEIL:
			if t < VEIL_TIME * 0.5:
				Poses.windup(sprite,[0,3,4,5],t,0.39,_step_frame,"king")
			else:
				Poses.quarter(sprite,"king",[0,3,4,5],smoothstep(0,0.39,VEIL_TIME-t))
		State.BLIZZARD:
			# The three spells finish their tells with different silhouettes:
			# angled staff and open palm, upright staff, then a low two-hand grip.
			Poses.windup(sprite,[0,3,8,6],t,LIFT,_step_frame,"king")
		State.VOLLEY:
			Poses.quarter(sprite,"king",[6,7],smoothstep(0,0.18,t))
		State.FROST_DRAW:
			Poses.windup(sprite,[0,3,8],t,GATHER,_step_frame,"king")
		State.FROST_BREAK:
			if t < 0.18:
				Poses.quarter(sprite,"king",[8,9],smoothstep(0,0.10,t))
			else:
				Poses.quarter(sprite,"king",[9,8],smoothstep(0.18,THAW,t))
		State.GALE_WINDUP:
			if _previous_state == State.GUARD and t < UNFOLD:
				# Let a last-tick block finish recoiling inside the wind-up,
				# without moving the wave's release or rewinding the shield.
				var spill := maxf(0,_bind_at+RECOIL-WARD)
				if t < spill:
					Poses.quarter(sprite,"seal",[63,64],smoothstep(_bind_at,_bind_at+RECOIL,WARD+t))
				else:
					Poses.quarter(sprite,"seal",[64,65,60,0],inverse_lerp(spill,UNFOLD,t))
			else:
				var delay := UNFOLD if _previous_state == State.GUARD else 0.0
				Poses.windup(sprite,[0,3,4],t-delay,GALE_DRAW-delay,_step_frame,"king")
		State.GALE_CAST:
			Poses.quarter(sprite,"king",[4,5],smoothstep(0,0.17,t))
		State.RECOVERY:
			var progress := smoothstep(0,_recovery_duration-0.16,t)
			match _previous_state:
				State.GUARD:
					Poses.quarter(sprite,"seal",[63,65,60,0],progress)
				State.FROST_BREAK:
					Poses.quarter(sprite,"king",[8,3,0],progress)
				State.GALE_CAST:
					Poses.quarter(sprite,"king",[5,4,3,0],progress)
				State.VOLLEY:
					Poses.quarter(sprite,"king",[7,3,0],progress)
				_:
					# The opening salute has already returned to a planted stance.
					sprite.frame = 0
		State.STAGGER, State.HURT:
			var duration := _stun if state == State.STAGGER else 0.20
			if _previous_state == State.VOLLEY and t < 0.09:
				Poses.quarter(sprite,"seal",[7,10],t/0.09)
			else:
				Poses.quarter(sprite,"seal",[10,0],smoothstep(duration-0.18,duration,t))
		State.DEAD:
			sprite.frame = 11


func _draw() -> void:
	if _is_dead: return
	match state:
		State.VEIL:
			Step.paint(self,_veil_from,_veil_to,_crossing())
		State.FROST_DRAW,State.FROST_BREAK:
			for i in _pillars.size():
				var x := _pillars[i]-global_position.x
				var age := _state_timer - i*RISE
				if state == State.FROST_DRAW: age -= GATHER
				var gather := smoothstep(-0.62,0.0,age)
				var peak := smoothstep(-0.02,0.10,age)
				var melt := 1.0-smoothstep(0.25,THAW,age)
				var h := gather*(17.0+83.0*peak)*melt
				if h > 0:
					draw_texture_rect_region(Forms.FORMS,Rect2(x-51,FLOOR_Y+2-h,102,h),
							Forms.SPIRE,Color(0.88,1.1,1.26,gather*melt))


func blade_reply() -> int:
	return RiderImpact.Reply.LIFT


func take_damage(amount: int, hit_pos: Vector2 = Vector2.ZERO) -> bool:
	if not has_solid_body() or amount <= 0: return false
	var from_x := hit_pos.x
	if hit_pos == Vector2.ZERO and is_instance_valid(_player): from_x = _player.global_position.x
	var actual := amount
	if state == State.GUARD and _state_timer >= PLATE_UP:
		if (from_x-global_position.x)*_facing > 0:
			actual = maxi(1,roundi(amount*0.15))
			if not _deflected: _bind_at = maxf(_state_timer,BRACE)
			_deflected = true
		else:
			_stagger(1.02)
	_reaction.kick(global_position.x-from_x,0.024 if actual < amount else (0.12 if counter_open else 0.066))
	var answered := counter_open
	if answered:
		counter_open = false
		GameManager.on_boss_hit()
	hp -= actual
	if hp <= 0:
		_die()
	elif not _narrative_intro_active:
		_flash = 1.0
	return answered


func take_posture_damage(amount: int, _hit_pos: Vector2 = Vector2.ZERO) -> bool:
	if not has_solid_body() or state in [State.VEIL,State.STAGGER] or _narrative_intro_active:
		return false
	if amount <= 0 or _break_lock > 0.0 or state in [State.FROST_BREAK, State.GALE_CAST]:
		return false
	_posture += amount
	if _posture < 28:
		return false
	_posture = 0
	_break_lock = 4.0
	_stagger(0.96)
	return true


func _die() -> void:
	if _is_dead: return
	_is_dead = true
	Thaw.release(self, Thaw.Keeper.HERZEN)
	_clear_shards()
	_gale.cancel()
	_change_state(State.DEAD)
	GameManager.gain_exp(exp_reward)
	GameManager.award_keeper_gold(56, get_parent(), global_position)
	GameManager.has_goggles_part = true   # 用于升级雪镜二级
	GameManager.set_story_flag("boss2_defeated", true)
	# 进化 #2 → 解锁后空翻（二段跳）+ 提升等级上限至 7
	GameManager.evolve()
	_spawn_boss_reward()
	GameManager.on_enemy_killed()
	defeated.emit()

func _spawn_boss_reward() -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var reward := Reward.instantiate()
	parent_node.add_child(reward)
	reward.launch(EquipmentManager.Slot.GOGGLES, global_position + Vector2.UP * 14)

# ── Area 回调 ───────────────────────────────────────────────
func _on_detect_area_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_player = body

func _on_detect_area_body_exited(body: Node) -> void:
	if _is_dead: return
	if body == _player and not Rules.in_live_court(self, body):
		_player = null
