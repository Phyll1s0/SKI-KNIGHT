extends StaticBody2D

const _HIT_EFFECT := preload("res://scenes/effects/HitEffect.tscn")
const _STAGE_SCALING := preload("res://scripts/systems/EnemyStageScaling.gd")
const PAGES := [
	preload("res://assets/generated/animation/guardian_spurs_watch.webp"),
	preload("res://assets/generated/animation/guardian_spurs_motion.webp"),
	preload("res://assets/generated/animation/guardian_spurs_cast.webp")
]
const FEET := [468,468,468,468,468,468,467,467,467,466,466,466,469,469,469,469,469,469]
const _COMBAT_RULES := preload("res://scripts/systems/EnemyCombatRules.gd")
const _ANIMATION_TIMELINE := preload("res://scripts/systems/EnemyAnimationTimeline.gd")

# 冰球炮台：固定位置，朝玩家方向定时发射冰球弹丸

@export var max_hp: int = 55
@export var attack_damage: int = 12
@export var fire_interval: float = 1.9   # 发射间隔（秒）
@export var detect_range: float = 380.0  # 探测距离
@export var min_fire_distance: float = 72.0
@export var aim_lead_time: float = 0.20
@export var require_clear_shot: bool = true
@export var exp_reward: int = 20
@export var gold_min: int = 1
@export var gold_max: int = 2
@export var iceball_scene: PackedScene = preload("res://scenes/enemies/IceBall.tscn")

const FRAME_IDLE := 0
const FRAME_CHARGE := 2
const FRAME_FIRE := 16
const _TERRAIN_MASK := 1

const CHARGE_DURATION := 0.65
const AIM_LOCK_DURATION := 0.25
const FIRE_DURATION := 0.18
const RECOVERY_DURATION := 1.20

enum State { IDLE, CHARGE_TRACK, CHARGE_LOCKED, FIRE_ACTIVE, RECOVERY, DEAD }

var hp: int = max_hp
var _region: Node
var _fire_timer: float = 0.0
var _is_dead: bool = false
var _player: CharacterBody2D = null
var state: State = State.IDLE
var _state_timer: float = 0.0
var _watch_clock := 0.0
var _locked_aim_direction := Vector2.RIGHT
var _base_sprite_scale: Vector2 = Vector2.ONE
var _aim_line: Line2D = null

@onready var sprite: Sprite2D = $Sprite2D
@onready var body_collision: CollisionShape2D = $CollisionShape2D
@onready var detect_area: Area2D = $DetectArea
@onready var muzzle: Marker2D = $Muzzle

var _stance := _ANIMATION_TIMELINE.new()
var _sampled_at := Vector2.INF

func _ready() -> void:
	_apply_stage_scaling()
	_watch_clock = fposmod(global_position.x * 0.01, 2.70)
	add_to_group("enemy")
	_fire_timer = randf_range(0.0, fire_interval)
	_apply_generated_sprite_sheet()
	if sprite != null:
		_base_sprite_scale = sprite.scale
		sprite.frame = FRAME_IDLE
	set_collision_layer_value(1, false)
	set_collision_layer_value(3, true)
	detect_area.set_collision_mask_value(1, false)
	detect_area.set_collision_mask_value(2, true)
	_COMBAT_RULES.register_spawn(self)
	_ensure_aim_line()

func _apply_stage_scaling() -> void:
	_region = _STAGE_SCALING.apply(self, [&"attack_damage"])
	hp = max_hp

func _apply_generated_sprite_sheet() -> void:
	if sprite == null:
		return
	sprite.texture = PAGES[0]
	sprite.hframes = 3
	sprite.vframes = 2
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.scale = Vector2.ONE * 0.119
	_ANIMATION_TIMELINE.align_soles(sprite, $CollisionShape2D, FEET[FRAME_IDLE])

func _physics_process(delta: float) -> void:
	if _is_dead:
		return
	if global_position != _sampled_at:
		_stance.sample_ground(self, body_collision)
		_sampled_at = global_position

	# 保底玩家检测
	if not is_instance_valid(_player):
		for node in get_tree().get_nodes_in_group("player"):
			if global_position.distance_to(node.global_position) <= detect_range \
					and _COMBAT_RULES.can_chase(self, node, detect_range):
				_player = node
				break
	if is_instance_valid(_player) and not _COMBAT_RULES.can_chase(self, _player, detect_range):
		_player = null
		_set_idle()

	match state:
		State.IDLE:
			_fire_timer = maxf(_fire_timer - delta, 0.0)
			if _fire_timer <= 0.0 and is_instance_valid(_player):
				var dist := global_position.distance_to(_player.global_position)
				if dist >= min_fire_distance and dist <= detect_range:
					_start_charge()
		State.CHARGE_TRACK:
			_state_timer -= delta
			_aim_at_player()
			if not is_instance_valid(_player) or not _has_clear_shot():
				_set_idle()
				return
			_update_aim_line(_get_aim_direction(), Color(0.48, 0.86, 1.0, 0.66))
			if _state_timer <= 0.0:
				_locked_aim_direction = _get_aim_direction()
				state = State.CHARGE_LOCKED
				_state_timer = AIM_LOCK_DURATION
				_update_aim_line(_locked_aim_direction, Color(1.0, 0.74, 0.24, 0.92))
		State.CHARGE_LOCKED:
			_state_timer -= delta
			_update_aim_line(_locked_aim_direction, Color(1.0, 0.58, 0.20, 0.96))
			if _state_timer <= 0.0:
				_do_fire()
		State.FIRE_ACTIVE:
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.RECOVERY
				_state_timer = RECOVERY_DURATION
				_hide_aim_line()
		State.RECOVERY:
			_state_timer -= delta
			if _state_timer <= 0.0:
				_fire_timer = _reload_delay()
				_set_idle()
	_update_attack_visual(delta)

func _update_attack_visual(delta: float = 0.0) -> void:
	if sprite == null or _is_dead:
		return
	var load := 0.0
	var lean := 0.0
	var pose := FRAME_IDLE
	match state:
		State.IDLE:
			# Stagger the eyelids by location, without drawing from the gameplay RNG.
			_watch_clock = fposmod(_watch_clock + delta, 2.70)
			if _watch_clock < 0.36:
				pose = _ANIMATION_TIMELINE.frame_at([3,5,4,12,4,5],_watch_clock,0.36)
			else:
				# Only cold, unlit lenses while reloading. Amber means aim lock.
				pose = _ANIMATION_TIMELINE.frame_at([7,0,7,1,7,0,13,6,0],_watch_clock-0.36,2.34)
			load = 0.023 * sin(_watch_clock * TAU / 2.70)
		State.CHARGE_TRACK:
			var t := 1.0 - _state_timer/(CHARGE_DURATION-AIM_LOCK_DURATION)
			pose = _ANIMATION_TIMELINE.frame_at([13,7,14,1,8],t,1)
			load = -0.055*t
		State.CHARGE_LOCKED:
			pose = 15 if _state_timer>0.14 else FRAME_CHARGE
			load = -0.055
		State.FIRE_ACTIVE:
			pose = 16 if _state_timer>0.105 else 9
			var kick := sin(PI*clampf(1.0-_state_timer/FIRE_DURATION,0.0,1.0))
			load = 0.14*kick
			lean = (-0.14 if not sprite.flip_h else 0.14)*kick
		State.RECOVERY:
			pose = _ANIMATION_TIMELINE.frame_at([9,10,10,17,12,12,6,11,0],RECOVERY_DURATION-_state_timer,RECOVERY_DURATION)
	_show_frame(pose)
	_stance.plant_on_snow(sprite, body_collision, FEET[pose], _base_sprite_scale, lean, load, delta, 0.22)

func _show_frame(pose: int) -> void:
	if sprite.texture != PAGES[pose/6]: sprite.texture = PAGES[pose/6]
	sprite.frame = pose%6

func _start_charge() -> void:
	_aim_at_player()
	if not _has_clear_shot():
		_set_idle()
		return
	state = State.CHARGE_TRACK
	_state_timer = CHARGE_DURATION - AIM_LOCK_DURATION
	_update_aim_line(_get_aim_direction(), Color(0.48, 0.86, 1.0, 0.66))
	if sprite:
		_show_frame(1)
		sprite.modulate = Color.WHITE
		sprite.scale = _base_sprite_scale

func _do_fire() -> void:
	if _locked_aim_direction == Vector2.ZERO:
		_set_idle()
		return
	state = State.FIRE_ACTIVE
	_hide_aim_line()
	SoundManager.play_enemy_action(self, SoundManager.Action.FROST)
	_state_timer = FIRE_DURATION
	if sprite:
		_show_frame(FRAME_FIRE)
		sprite.modulate = Color.WHITE
		sprite.scale = _base_sprite_scale
	var ball = iceball_scene.instantiate()
	get_parent().add_child(ball)
	ball.global_position = muzzle.global_position
	ball.set("damage", attack_damage)
	ball.init(_locked_aim_direction)

func _set_idle() -> void:
	if not _is_dead:
		state = State.IDLE
	_hide_aim_line()
	if sprite and not _is_dead:
		_show_frame(FRAME_IDLE)
		sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
		sprite.scale = _base_sprite_scale

func _ensure_aim_line() -> void:
	_aim_line = Line2D.new()
	_aim_line.name = "AimTelegraph"
	_aim_line.width = 2.5
	_aim_line.z_index = 8
	_aim_line.visible = false
	add_child(_aim_line)

func _update_aim_line(direction: Vector2, color: Color) -> void:
	if _aim_line == null or direction == Vector2.ZERO:
		return
	var origin := muzzle.global_position
	var end := origin + direction * detect_range
	var cover := _terrain_hit(end)
	if not cover.is_empty():
		end = cover.position
	_aim_line.points = PackedVector2Array([to_local(origin), to_local(end)])
	_aim_line.default_color = color
	_aim_line.visible = true

func _hide_aim_line() -> void:
	if _aim_line != null:
		_aim_line.visible = false

func _aim_at_player() -> void:
	var dir := _get_aim_direction()
	if dir == Vector2.ZERO:
		return
	if sprite != null:
		sprite.flip_h = dir.x < 0.0
	if muzzle != null:
		muzzle.position.x = absf(muzzle.position.x) * (-1.0 if dir.x < 0.0 else 1.0)

func _get_aim_direction() -> Vector2:
	if not is_instance_valid(_player):
		return Vector2.ZERO
	var target_position := _player.global_position + _player.velocity * aim_lead_time
	var dir := target_position - muzzle.global_position
	if dir.length_squared() <= 1.0:
		return Vector2.ZERO
	return dir.normalized()

func _reload_delay() -> float:
	var delay := maxf(fire_interval - RECOVERY_DURATION, 0.30)
	if is_instance_valid(_region) and _region.encounter_chapter == 2 and GameManager.has_story_flag("glacier_melt_beacon_lit"):
		delay += 0.65
	return delay

func _has_clear_shot() -> bool:
	if is_instance_valid(_player) and is_instance_valid(_region) and _region.has_method("blocks_turret_sight"):
		if _region.blocks_turret_sight(_player.global_position):
			return false
	if not require_clear_shot or not is_instance_valid(_player):
		return true
	if not _terrain_hit(_player.global_position).is_empty():
		return false
	return _player.velocity.is_zero_approx() or _terrain_hit(_player.global_position + _player.velocity * aim_lead_time).is_empty()

func _terrain_hit(end: Vector2) -> Dictionary:
	var query := PhysicsRayQueryParameters2D.create(muzzle.global_position, end, _TERRAIN_MASK, [get_rid()])
	query.hit_from_inside = true
	return get_world_2d().direct_space_state.intersect_ray(query)

func take_damage(amount: int, _hit_pos: Vector2 = Vector2.ZERO) -> void:
	if _is_dead:
		return
	hp -= amount
	# 受击粒子特效
	var fx := _HIT_EFFECT.instantiate()
	get_parent().add_child(fx)
	fx.strike(global_position, _hit_pos)
	# 受击闪白（不打断充能帧，只改颜色）
	if sprite:
		var tween := create_tween()
		tween.tween_property(sprite, "modulate", Color(2, 2, 2), 0.05)
		tween.tween_property(sprite, "modulate", Color(1, 1, 1), 0.1)
	if hp <= 0:
		_die()

func take_posture_damage(_amount: int, _hit_pos: Vector2 = Vector2.ZERO) -> void:
	if _is_dead or state == State.RECOVERY:
		return
	state = State.RECOVERY
	_state_timer = 0.60
	_hide_aim_line()
	_set_idle_visual_only()

func _set_idle_visual_only() -> void:
	if sprite != null and not _is_dead:
		_show_frame(FRAME_IDLE)
		sprite.modulate = Color.WHITE
		sprite.scale = _base_sprite_scale

func _die() -> void:
	_is_dead = true
	state = State.DEAD
	_hide_aim_line()
	if sprite:
		_show_frame(12)
		sprite.modulate = Color(0.5, 0.5, 0.5, 1.0)
		sprite.scale = _base_sprite_scale
	GameManager.gain_exp(exp_reward)
	var gold_amount: int = randi_range(gold_min, gold_max)
	GameManager.drop_gold(gold_amount, get_parent(), global_position)
	GameManager.on_enemy_killed()
	var tween := create_tween()
	tween.tween_interval(0.3)
	tween.tween_property(self, "modulate:a", 0.0, 0.4)
	tween.tween_callback(queue_free)

func _on_detect_area_body_entered(body: Node) -> void:
	if body.is_in_group("player") and _COMBAT_RULES.can_chase(self, body, detect_range):
		_player = body

func _on_detect_area_body_exited(body: Node) -> void:
	if body == _player:
		_player = null
