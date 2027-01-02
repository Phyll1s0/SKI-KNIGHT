extends CharacterBody2D

signal passage_covered
signal attack_performed(world_position: Vector2, snowflow_ratio: float)
signal back_cut(target: Node2D)
signal landed(descent: float)
# Once per linked downhill-to-uphill turn. The journal owns first discovery.
signal slope_turned(on_ice: bool)

# ── Stats ──────────────────────────────────────────────────
@export var max_hp: int = 100
@export var snow_underfoot := true
var hp: int = max_hp

# ── Movement ───────────────────────────────────────────────
@export var walk_speed: float = 210.0      # 上坡蹬行及空中转向基准
@export var ski_accel: float = 720.0       # 地面加速度
@export var ski_friction: float = 260.0    # 平地滑行减速度（冰雪摩擦）
@export var air_friction: float = 340.0
@export var basic_brake_friction: float = 1000.0
@export var turn_assist_accel: float = 980.0
@export var max_ski_speed: float = 580.0
@export var jump_force: float = -540.0
@export var gravity: float = 980.0
@export var fall_damage_height_threshold: float = 300.0
@export var fall_damage_divisor: float = 10.0
@export var fall_damage_base: int = 10
const _FALL_DAMAGE_MULTIPLIER: float = 0.5
const SnowPatch := preload("res://scripts/patrol/SnowPatch.gd")
const SkiTurn := preload("res://scripts/player/SkiTurn.gd")
var _turn := SkiTurn.new()
const RiderVisuals := preload("res://scripts/player/RiderVisuals.gd")
const Wrap := preload("res://scripts/player/NorthScarf.gd")
var _wrap: Wrap
var _borrowed_scarf := false
const _BASE_SPRITE_SCALE := RiderVisuals.BASE_SCALE
const Skis := preload("res://scripts/player/TwinSkis.gd")
const _VISUAL_ROTATION_LERP: float = 0.18
const _VISUAL_SCALE_LERP: float = 0.22
const _VISUAL_OFFSET_LERP: float = 0.20
const _LANDING_SQUASH_DURATION: float = 0.16
const _JUMP_STRETCH_DURATION: float = 0.18
const _ATTACK_POSE_DURATION: float = 0.29
const _SWORD_START := 0.055
const _SWORD_END := 0.185
const _SWING_KEYS := [0.0,0.015,0.032,0.048,_SWORD_START,0.08,0.096,0.112,0.129,0.145,0.161,_SWORD_END,_SWORD_END+0.019,0.25]
var _strike_facing := 1
const EDGE_WINDOW := 0.78
var edge_time := 0.0
var edge_speed := 0.0
var _spring_jump := false
const _AIR_KICK_TIME := 0.28
var _air_kick := 0.0
var _edge_planted := false
var _frost_edge := false
var _riposte := false
var _strike_speed := 0.0
var _glide_cut := false
var _brake_held := false
var wax_remaining := 0.0
var snow_patches: Array[SnowPatch] = []
var snow_contact := preload("res://scripts/player/SnowContact.gd").new()
var trail_imprint := preload("res://scripts/player/TrailImprint.gd").new()
var _home_braking := 0.0
var _lab_brake := false
var _brake_started := false
const Impact := preload("res://scripts/systems/BladeImpact.gd")
const Sparks := preload("res://scripts/effects/SteelContact.gd")
var _impact_at := -1.0
var _impact_pause := 0.0
var _impact_lean := 0.0
var _impact_point := Vector2.ZERO
var _reply := RiderImpact.Reply.NORMAL
enum BladeDraw { WIDE, CLOSE, HIGH }
var _blade_draw := BladeDraw.WIDE
var _contacted_patrols := {}
const RiderVfx := preload("res://scripts/player/RiderVfx.gd")
var _fx: RiderVfx
var _stride_phase := 0.0
var _settle_time := 0.0
var _brake_load := 0.0
var _landing_load := 0.0
var _rest_phase := 0.0
var _gesture := "gather"
var _fieldwork_remaining := 0.0
const _NOD_DURATION := 0.68
var _nod_remaining := 0.0
var _reach_dir := 1.0
var _passage_shade: ColorRect
const _DEPTH_IN := 0.26
const _DEPTH_OUT := 0.23
var _depth_elapsed := -1.0
var _depth_carriage: Node2D
var _park_on_arrival := false
var _station_brake := false
var _station_action: CanvasItem
var _station_push := 0.0
var _ski_stop := KinematicCollision2D.new()
var _flag_recovery := false
var _depth_target := Vector2.ZERO
var _depth_foot := Vector2.ZERO
var _depth_start_scale := Vector2.ONE
var _depth_start_rotation := 0.0
const _EDGE_SETTLE := preload("res://assets/generated/animation/knight_edge_settle.tres")
const _BLONDE_SKIN_UNLOCK_FLAG := "heroine_blonde_skin_unlocked"
const _BLONDE_SKIN_EQUIPPED_FLAG := "heroine_blonde_skin_equipped"
const _SNOW_SPRAY_MIN_SPEED: float = 120.0
const _SNOWFLOW_TIER_ONE_DAMAGE_MULT: float = 1.15
const _SNOWFLOW_TIER_TWO_DAMAGE_MULT: float = 1.30
const _COYOTE_TIME: float = 0.13
const _JUMP_BUFFER_TIME: float = 0.15
const _ATTACK_BUFFER_TIME: float = 0.18
const _JUMP_RELEASE_MULTIPLIER: float = 0.52
const _HURT_CONTROL_ASSIST_TIME: float = 0.34
const _HURT_CONTROL_ASSIST_MULTIPLIER: float = 1.75

# ── Attack ─────────────────────────────────────────────────
@export var attack_damage: int = 20
@export var attack_cooldown: float = 0.55
@export var attack_forward_reach: float = 90.0
@export var attack_vertical_size: float = 40.0

var _attack_timer: float = 0.0
var _is_attacking: bool = false
var _attack_buffer_timer: float = 0.0

# ── Ice Blade skill ────────────────────────────────────────
@export var ice_blade_damage: int = 20
@export var ice_blade_cooldown: float = 0.8
var _skill_timer: float = 0.0
const ICE_BLADE_SCENE := preload("res://scenes/player/IceBlade.tscn")
const _EQUIPMENT_PICKUP_SCENE := preload("res://scenes/systems/EquipmentPickup.tscn")

# ── Hit / invincibility ────────────────────────────────────
@export var invincible_duration: float = 1.45
@export var knockback_force: float = 80.0
@export var knockback_vertical_force: float = -58.0
@export var log_damage_sources: bool = true
var _invincible_timer: float = 0.0
var _is_dead: bool = false
var _last_damage_source: String = "未知伤害"
var _respawn_grace: bool = false  # 复活无敌期间不播 hurt 动画

# ── State ──────────────────────────────────────────────────
var _climb_time := 0.0
var _on_uphill: bool = false   # 正在上坡（走路动画 而非滑雪）
var _facing: int = 1   # 1 = right, -1 = left
var _last_safe_position: Vector2 = Vector2.ZERO
const FrostShot := preload("res://scripts/enemies/IceBall.gd")
var _returned_ice := false
var _attack_hit_bodies: Dictionary = {}
var _carving_dash_timer: float = 0.0
var _carving_dash_cooldown_timer: float = 0.0
var _carving_dash_dir: float = 1.0
var _airborne_peak_y: float = 0.0
var _last_grounded_y: float = 0.0
var _on_ice_surface := false
var _landing_squash_timer: float = 0.0
var _jump_stretch_timer: float = 0.0
var _attack_visual_timer: float = 0.0
var _snow_spray_timer: float = 0.0
var _current_anim_name: String:
	get: return _visuals.current
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
# A buffered tap can be released before the frame it leaves a moving roof.
var snow_takeoff := false
var _reset_tick := -2
var _tap_in_buffer := false
var _carried_rise := false
var _gripping_until := -1
var _hurt_control_timer: float = 0.0
var _flinch_timer := 0.0
var _hit_weight := RiderImpact.LIGHT
var _push_dir := 1.0
var _hit_facing := 1
var _stagger_timer := 0.0
var _melee_chain_timer: float = 0.0
var _ember_cooldown := 0.0
var _melee_chain_count: int = 0
var _oath_detection_timer: float = 0.0
var _oath_target_nearby := false
var _oath_detection_ring: Line2D = null

# 冲撞速度阈值：超过此速度时攻击会触发冲撞伤害加成
@export var collision_speed_threshold: float = 350.0
@export var helmet_collision_forward_range: float = 56.0
@export var helmet_collision_vertical_range: float = 52.0
var _helmet_query_shape: RectangleShape2D = RectangleShape2D.new()

# ── Node refs ──────────────────────────────────────────────
@onready var sprite: Sprite2D = $Sprite2D
@onready var _skis: Skis = $Sprite2D/TwinSkis
@onready var attack_area: Area2D = $AttackArea
@onready var attack_collision: CollisionShape2D = $AttackArea/AttackCollision
@onready var anim: AnimationPlayer = get_node_or_null("AnimationPlayer")
@onready var _visuals := RiderVisuals.new(sprite, _skis, anim)
@onready var _parcel_moves := preload("res://scripts/player/ParcelMoves.gd").new()
@onready var _camera: Camera2D = $Camera2D
var _base_follow := 0.0
var _last_follow := 0.0
var _draw_step := Vector2.ZERO
var _pose_origin := Vector2.ZERO
var _draw_phase := 0.5

func _ready() -> void:
	add_to_group("player")
	add_child(_parcel_moves)
	_sync_held_brake()
	SceneManager.scene_transition_started.connect(_end_attacks)
	landed.connect(trail_imprint.landing)
	slope_turned.connect(trail_imprint.turn)
	refresh_cosmetic_skin()
	sprite.frame_changed.connect(_register_board_contact)
	_fx = RiderVfx.new(self, sprite)
	_fx.ribbon.draw.connect(_draw_sword_ribbon)
	attack_area.monitoring = false
	# 场景加载时清除死亡重试状态（死亡后场景重载，旧实例的 await 不会继续执行）
	GameManager.clear_death_retry_state()
	GameManager.hp_changed.connect(_on_game_hp_changed)
	# 从 GameManager 同步 HP，确保跨地图 HP 保留
	_on_game_hp_changed(GameManager.player_hp, GameManager.player_max_hp)
	_visuals.configure(_SWING_KEYS, _ATTACK_POSE_DURATION, _AIR_KICK_TIME)
	if not GameManager.story_flag_changed.is_connected(_on_story_flag_changed):
		GameManager.story_flag_changed.connect(_on_story_flag_changed)
	EquipmentManager.equipment_changed.connect(_on_equipment_changed)
	SkillManager.skill_unlocked.connect(func(_skill: int): _apply_equipment_stats())
	_apply_equipment_stats()
	# 玩家在 layer 2，不与敌人体 (layer 3) 发生物理碰撞
	set_collision_layer_value(1, false)
	set_collision_layer_value(2, true)
	attack_area.set_collision_mask_value(1, false)
	attack_area.set_collision_mask_value(3, true)
	attack_area.area_entered.connect(_meet_ice)
	$RiderContact.body_exited.connect(func(body: Node2D): _contacted_patrols.erase(body))
	_update_attack_hitbox()
	_last_safe_position = global_position
	_airborne_peak_y = global_position.y
	_last_grounded_y = global_position.y
	_ensure_oath_detection_ring()

func refresh_cosmetic_skin() -> void:
	if sprite == null:
		return
	var blonde := GameManager.has_story_flag(_BLONDE_SKIN_UNLOCK_FLAG) \
		and GameManager.has_story_flag(_BLONDE_SKIN_EQUIPPED_FLAG)
	_visuals.set_skin(blonde, $CollisionShape2D)
	_refresh_scarf()

# A loan for the descent, local to this rider. Only the photograph unlocks
# a permanent outfit. Respect the campfire choice on later challenges.
func borrow_scarf(from: Vector2, wind: float) -> void:
	if _wrap or GameManager.has_story_flag(Wrap.Fate.PRINT):
		return
	_borrowed_scarf = true
	_refresh_scarf()
	_wrap.receive(from, wind)

func return_scarf() -> void:
	if _borrowed_scarf:
		_borrowed_scarf = false
		_refresh_scarf()

func _refresh_scarf() -> void:
	var wear := _borrowed_scarf or (GameManager.has_story_flag(Wrap.Fate.PRINT) and GameManager.has_story_flag(Wrap.Fate.SCARF))
	if wear and not _wrap:
		_wrap = Wrap.new()
		_wrap.name = "NorthScarf"
		_wrap.collar = RiderVisuals.COLLAR[sprite.frame]
		sprite.add_child(_wrap)
		sprite.frame_changed.connect(_place_wrap)
	elif not wear and _wrap:
		sprite.frame_changed.disconnect(_place_wrap)
		_wrap.queue_free()
		_wrap = null

func _place_wrap() -> void:
	_wrap.collar = RiderVisuals.COLLAR[sprite.frame] + _visuals.shoulder

func _on_story_flag_changed(flag_name: String, _value: bool) -> void:
	if flag_name in [Wrap.Fate.PRINT,Wrap.Fate.SCARF]:
		_refresh_scarf()
	if flag_name == _BLONDE_SKIN_UNLOCK_FLAG or flag_name == _BLONDE_SKIN_EQUIPPED_FLAG:
		refresh_cosmetic_skin()

func _on_game_hp_changed(current: int, maximum: int) -> void:
	max_hp = maximum
	hp = current
	attack_damage = GameManager.player_attack
	ice_blade_damage = GameManager.player_attack

func _on_equipment_changed(_slot: int, _level: int) -> void:
	_apply_equipment_stats()

func _apply_equipment_stats() -> void:
	# 雪板升级：最高速度加成；叠加平行式滑雪技能
	max_ski_speed = EquipmentManager.ski_speed()
	# 攻击框位置随雪镜距离加成更新（在攻击时动态取）
	_update_attack_hitbox()

func _update_attack_hitbox() -> void:
	if attack_collision == null or attack_collision.shape == null:
		return
	var range_bonus: float = EquipmentManager.attack_range_bonus()
	var forward_reach: float = attack_forward_reach * (1.0 + range_bonus)
	var shape: RectangleShape2D = attack_collision.shape as RectangleShape2D
	if shape != null:
		shape.size = Vector2(forward_reach, attack_vertical_size)
	var direction := _strike_facing if _is_attacking else _facing
	attack_area.transform = _cut_pose(forward_reach, direction)

func _cut_pose(reach: float, direction: int) -> Transform2D:
	var angle := _grade()
	return Transform2D(angle, Vector2(0.5 * reach * direction, 0.0).rotated(angle))

func _cut_recovery() -> float:
	# A returned shard lets the next cut begin as the blade comes home.
	# Spending it on a spring instead leaves the normal cooldown intact.
	return minf(_attack_timer, _attack_visual_timer) if _frost_edge else _attack_timer


# Preview the equipped blade on the current grade without activating the Area.
# A moving lesson can lead the skier, a counter must already be in reach.
func can_land_cut(foe: CollisionObject2D, opening: float, lead := 0.0) -> bool:
	var recovery := _cut_recovery()
	if _is_dead or _stagger_timer > 0.0 or _is_attacking or _attack_buffer_timer > 0.0 \
			or recovery > _ATTACK_BUFFER_TIME or opening < recovery + _SWORD_START + 0.06:
		return false
	var core := foe.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if core == null or core.disabled or (foe.global_position.x - global_position.x) * _facing < 0:
		return false
	var blade := attack_collision.shape as RectangleShape2D
	var at := global_transform * _cut_pose(blade.size.x, _facing) * attack_collision.transform
	var motion := at.x * velocity.x * lead
	return blade.collide_with_motion(at, motion, core.shape, core.global_transform, Vector2.ZERO) \
		and CONTACT_RULES.share_lane(self, foe)

func _grade() -> float:
	return Vector2.UP.angle_to(get_floor_normal()) if is_on_floor() else 0.0

# Braking banks one charge. Only a strike or a planted takeoff can spend it.
func _update_edge(delta: float) -> void:
	edge_time = maxf(0.0, edge_time - delta)
	if edge_time == 0.0:
		_clear_edge()
	if not _brake_held or not is_on_floor():
		_edge_planted = false
	if not is_on_floor() or _stagger_timer > 0 or _carving_dash_timer > 0 or _is_attacking:
		return
	if _brake_started and get_snowflow_ratio() >= SnowOathManager.get_snowflow_tier_one_ratio():
		_frost_edge = false
		edge_speed = minf(absf(velocity.x), max_ski_speed)
		edge_time = edge_window()
		_edge_planted = true
		_settle_time = 0.34

func receive_first_edge() -> void:
	# The gift is a banked cut, not a forced dash into the rift.
	_frost_edge = false
	edge_speed = max_ski_speed
	edge_time = 3.2
	_settle_time = 0.34

func edge_window() -> float:
	const Marks := preload("res://scripts/systems/HiddenCache.gd")
	var base := EDGE_WINDOW*1.5 if TrailOptions.values.long_edge else EDGE_WINDOW
	return base + (Marks.EDGE_BONUS if Marks.trail_count() >= Marks.EDGE_AT else 0.0)

func _clear_edge() -> void:
	_edge_planted = false
	_frost_edge = false
	edge_speed = 0.0
	edge_time = 0.0

func trail_speed() -> float:
	return max_ski_speed + (70.0 if wax_remaining > 0.0 else 0.0)

func can_take_trail_action() -> bool:
	return not _is_dead and GameManager.player_hp > 0 and not aboard_balloon and not is_traversing_depth() \
			and _hurt_control_timer <= 0 and _stagger_timer <= 0 and not SceneManager.is_world_input_blocked()

# Even a short passage can put the boots back on the same stretch of snow.
# Never splice a half-finished swing or echo to the first step after a reset.
func can_link_trail_action(previous: Vector2, foot: Vector2, span := 96.0) -> bool:
	return Engine.get_physics_frames() > _reset_tick + 1 \
			and previous.distance_squared_to(foot) < span * span and can_take_trail_action()

# A taut line or an updraft limits free fall. Landing damage uses height,
# so retain the drop equivalent to the remaining downward speed.
func ease_descent(limit: float, supported := false) -> void:
	if velocity.y <= limit and not supported:
		return
	# A load-bearing cable may be descending more slowly than the limit.
	# Only a speed clamp or a live grip should shorten the measured drop.
	velocity.y = minf(velocity.y, limit)
	var fall := maxf(velocity.y, 0.0)
	_airborne_peak_y = maxf(_airborne_peak_y, global_position.y - fall * fall / (2.0 * gravity))

func warm_runners() -> void:
	wax_remaining = 2.5
	if not _brake_held and not _is_dead and _stagger_timer <= 0 and absf(velocity.x) > 95:
		velocity.x = signf(velocity.x) * minf(trail_speed(), absf(velocity.x) + 70.0)

func _underfoot() -> SnowPatch:
	if is_on_floor():
		var foot := global_position + Vector2.DOWN * 24
		for patch in snow_patches:
			if patch.touches(foot):
				return patch
	return null

func _strike_flow() -> float:
	return maxf(get_snowflow_ratio(), _strike_speed / maxf(max_ski_speed, 1.0))

func _get_attack_damage_value() -> int:
	var speed_bonus: int = int(maxf(absf(velocity.x), _strike_speed) / 50.0)
	var equipment_mult: float = 1.0 + EquipmentManager.attack_damage_bonus()
	# A riposte gets first-tier damage without inventing speed for a
	# challenge, a second banked cut or the braking achievement.
	var tier := maxi(_flow_tier(_strike_flow()), 1 if _riposte else 0)
	var snowflow_mult := _flow_multiplier(tier)
	var oath_mult := SnowOathManager.get_snowflow_melee_multiplier() if snowflow_mult > 1.0 else 1.0
	if not is_on_floor() and SnowOathManager.is_equipped("sail_edge"):
		oath_mult *= 1.12
	# Flat smith bonuses are applied once, before the target's own defenses.
	var cut := roundi(float(attack_damage + speed_bonus) * equipment_mult * snowflow_mult * oath_mult)
	return cut + EquipmentManager.refit_bonus(EquipmentManager.Slot.SWORD) + EquipmentManager.board_cut(tier)

func get_snowflow_ratio() -> float:
	return clampf(absf(velocity.x) / maxf(max_ski_speed, 1.0), 0.0, 1.0)

func get_snowflow_damage_multiplier() -> float:
	return _flow_multiplier(_flow_tier(get_snowflow_ratio()))

func _flow_tier(ratio: float) -> int:
	if ratio >= SnowOathManager.get_snowflow_tier_two_ratio():
		return 2
	if ratio >= SnowOathManager.get_snowflow_tier_one_ratio():
		return 1
	return 0

func _flow_multiplier(tier: int) -> float:
	if tier == 2: return _SNOWFLOW_TIER_TWO_DAMAGE_MULT
	if tier == 1: return _SNOWFLOW_TIER_ONE_DAMAGE_MULT
	return 1.0

func _get_ice_blade_damage_value() -> int:
	return int(round(float(ice_blade_damage) * (1.0 + EquipmentManager.attack_damage_bonus())))

func pull_up_at_home() -> void:
	# The victory screen waits 0.45s. Coast to a stop before the edge of town.
	_turn.clear()
	_parcel_moves.reset()
	_home_braking = maxf(1400.0, absf(velocity.x) / 0.32)
	_cancel_swing()
	_clear_edge()
	_carving_dash_timer = 0.0

func _process(delta: float) -> void:
	var skiing := _camera.is_current() and is_physics_processing() and not _is_dead \
			and not aboard_balloon and not is_traversing_depth()
	# Room entry can change the chase rate. Leave zoom, limits and authored pans alone.
	if _camera.position_smoothing_speed != _last_follow:
		_base_follow = _camera.position_smoothing_speed
	# At steady speed the lag in seconds is 1 / rate - delta. Aim for 80 ms
	# at cruising speed without slowing an already faster camera.
	var fast := smoothstep(250.0, 620.0, absf(velocity.x)) if skiing else 0.0
	var chase := maxf(_base_follow, 1.0 / (0.08 + delta))
	_camera.position_smoothing_speed = lerpf(_base_follow, chase, fast)
	_last_follow = _camera.position_smoothing_speed

	# The camera scrolls between physics ticks. Centre the visual correction
	# on the usual draw phase so a clock locked to physics adds no delay.
	var fraction := Engine.get_physics_interpolation_fraction()
	_draw_phase = lerpf(_draw_phase, fraction, 1.0 - exp(-6.0 * delta))
	if not skiing:
		_clear_draw_step()
	elif _draw_step != Vector2.ZERO:
		sprite.position = _pose_origin + _draw_step * clampf(fraction - _draw_phase, -0.5, 0.5)
		if _fx.ribbon.visible:
			_fx.ribbon.queue_redraw()

func _clear_draw_step() -> void:
	# Never feed a sub-frame offset back into planting the boots or the next pose.
	if _draw_step != Vector2.ZERO:
		sprite.position = _pose_origin
		_draw_step = Vector2.ZERO

func _physics_process(delta: float) -> void:
	snow_takeoff = false
	_clear_draw_step()
	wax_remaining = maxf(0.0, wax_remaining - delta)
	if _is_dead or aboard_balloon:
		return
	if is_traversing_depth():
		_step_depth_passage(delta)
		return
	var was_on_floor: bool = is_on_floor()
	var home := _home_braking > 0.0
	if not home:
		_update_action_buffers(delta, was_on_floor)
	var patch := _underfoot()
	_on_ice_surface = patch != null and patch.kind == SnowPatch.ICE
	var grip := not _on_ice_surface or SkillManager.can_brake_on_ice()
	var braking := home or (grip and Input.is_action_pressed("brake"))
	_brake_started = braking and not _brake_held
	_brake_held = braking
	_settle_time = maxf(0.0, _settle_time - delta)
	if _brake_started and was_on_floor and absf(velocity.x) > 64.0:
		_brake_load = smoothstep(40.0, max_ski_speed, absf(velocity.x))
		_settle_time = lerpf(0.085, 0.19, _brake_load)
	if not home:
		_update_edge(delta)
		_parcel_moves.update(self, delta)
	if _brake_started and was_on_floor and absf(velocity.x) > 40.0:
		PlaytestTelemetry.record_brake(absf(velocity.x))
		if snow_underfoot:
			SoundManager.play_brake_snow(get_snowflow_ratio())
	# 掉坑死亡线由地图控制；有深层路线的地图会把它放到更低处。
	var pit_death_y := _get_current_pit_death_y()
	if pit_death_y > 0.0 and global_position.y > pit_death_y:
		if _crossing_pass(): return
		if _try_oath_fall_rescue():
			return
		die(true)
		return
	_attack_timer = max(_attack_timer - delta, 0.0)
	_carving_dash_timer = max(_carving_dash_timer - delta, 0.0)
	_carving_dash_cooldown_timer = max(_carving_dash_cooldown_timer - delta, 0.0)
	_landing_squash_timer = maxf(_landing_squash_timer - delta, 0.0)
	_jump_stretch_timer = maxf(_jump_stretch_timer - delta, 0.0)
	_attack_visual_timer = maxf(_attack_visual_timer - delta, 0.0)
	_air_kick = maxf(_air_kick - delta, 0.0)
	_fieldwork_remaining = maxf(0.0,_fieldwork_remaining-delta)
	if _nod_remaining > 0.0:
		_nod_remaining = maxf(0.0,_nod_remaining-delta) if _can_accept_keepsake() else 0.0
	_stride_phase = fmod(_stride_phase+absf(velocity.x)*delta/37.0,TAU)
	_snow_spray_timer = maxf(_snow_spray_timer - delta, 0.0)
	_hurt_control_timer = maxf(_hurt_control_timer - delta, 0.0)
	_flinch_timer = maxf(_flinch_timer - delta, 0.0)
	_stagger_timer = maxf(_stagger_timer - delta, 0.0)
	_melee_chain_timer = maxf(_melee_chain_timer - delta, 0.0)
	_ember_cooldown = maxf(_ember_cooldown - delta, 0.0)
	if _melee_chain_timer <= 0.0:
		_melee_chain_count = 0
	var _prev_inv := _invincible_timer
	_invincible_timer = max(_invincible_timer - delta, 0.0)
	if _prev_inv > 0.0 and _invincible_timer == 0.0:
		_respawn_grace = false
	if _prev_inv > 0.0:
		_update_hit_tint()
	if _invincible_timer <= 0.0 and $RiderContact.has_overlapping_bodies() and not _crossing_pass():
		_check_patrol_contacts()
		if _is_dead: return

	_apply_gravity(delta)
	if home:
		velocity.x = move_toward(velocity.x, 0.0, _home_braking * delta)
	else:
		var incoming := velocity.x
		_handle_movement(delta)
		snow_contact.ride(self, patch, delta, Input.get_axis("move_left", "move_right"), incoming)
		trail_imprint.sample(self, patch, delta, incoming)
		if _stagger_timer <= 0.0:
			_handle_jump()
			_handle_attack()
		_handle_skill(delta)
		_parcel_moves.glide(self, delta)
	air_drift = 0.0
	_fx.ribbon.visible = _is_attacking and attack_area.monitoring
	if _fx.ribbon.visible:
		_fx.ribbon.queue_redraw()

	# With zero velocity a floor snap can still creep across a steep sill.
	# Stop only during a parked landing. Normal skiing needs slope motion.
	var stop_before := floor_stop_on_slope
	var blocked := _against_buffer()
	if blocked:
		velocity.x = 0.0
	if _station_brake or blocked:
		floor_stop_on_slope = true
	var travelling := was_on_floor and velocity.y >= 0.0
	var start := global_position
	var approach := velocity
	var normal_snap := floor_snap_length
	if travelling:
		floor_snap_length = snow_contact.glide_snap(self, approach.x * delta)
	move_and_slide()
	floor_snap_length = normal_snap
	if not was_on_floor and approach.y < 0.0 and get_slide_collision_count() > 0:
		snow_contact.pass_under_shelf(self, start, approach)
	floor_stop_on_slope = stop_before
	if travelling and not is_on_floor() and velocity.y >= 0.0:
		snow_contact.rejoin_shelf(self)
	# A short passage can leave yesterday's floor contact on the body for
	# one tick. A real downward crossing still counts after the snap fails.
	if not is_on_floor() and velocity.y > 0.0:
		snow_contact.land_on_shelf(self, approach.x)
	var on_floor_now: bool = is_on_floor()
	_update_fall_damage_state(was_on_floor, on_floor_now)
	if _is_dead:
		return
	if on_floor_now:
		_last_safe_position = global_position
		if _turn.confirm_turn(self):
			var exit_patch := _underfoot()
			var on_ice := exit_patch != null and exit_patch.kind == SnowPatch.ICE
			if _turn.icy == on_ice:
				slope_turned.emit(on_ice)
			_turn.clear()
	else:
		_turn.clear()
	_handle_body_collision(delta)   # 头盔撞击伤害
	if _is_attacking and attack_area.monitoring:
		_update_attack_hitbox()
	_update_environment_feedback(on_floor_now)
	_update_oath_detection_pulse(delta)
	_update_sprite(delta)
	if not is_physics_interpolated_and_enabled() and _camera.is_current():
		_pose_origin = sprite.position
		_draw_step = get_position_delta() * smoothstep(250.0, 465.0, absf(velocity.x))

# Once the sling lets go, releasing the original jump cannot shorten
# the throw. A new jump (including a second jump) still has its own cut.
func launch_from_sling(impulse: Vector2) -> void:
	# Once the sling takes the weight, an earlier carving dash must
	# not overwrite its impulse on the next tick. Keep the cooldown.
	_carving_dash_timer = 0.0
	velocity = impulse
	_wind_foot = Vector2.INF
	_carried_rise = true


func echo_jump() -> void:
	if is_on_floor() and can_take_trail_action() and Input.is_action_pressed("jump"):
		_jump_buffer_timer = _JUMP_BUFFER_TIME
		_tap_in_buffer = false

# A release and the next press can share a physics tick. A tap ends
# with the button up. A renewed hold must keep its full takeoff, even
# when the press was buffered a few steps before landing.
func _jump_released() -> bool:
	return Input.is_action_just_released("jump") and not Input.is_action_pressed("jump")

func _update_action_buffers(delta: float, was_on_floor: bool) -> void:
	if was_on_floor:
		_coyote_timer = _COYOTE_TIME + (0.08 if SnowOathManager.is_equipped("swallow_tail") else 0.0)
	else:
		_coyote_timer = maxf(_coyote_timer - delta, 0.0)
	if Input.is_action_just_pressed("jump"):
		_jump_buffer_timer = _JUMP_BUFFER_TIME
		_tap_in_buffer = false
	else:
		_jump_buffer_timer = maxf(_jump_buffer_timer - delta, 0.0)
	if _jump_buffer_timer > 0.0 and _jump_released():
		_tap_in_buffer = true
	if Input.is_action_just_pressed("attack") and not _crossing_pass():
		_attack_buffer_timer = _ATTACK_BUFFER_TIME
	else:
		_attack_buffer_timer = maxf(_attack_buffer_timer - delta, 0.0)

# ── Gravity ────────────────────────────────────────────────
func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y += gravity * delta

func _get_current_pit_death_y() -> float:
	var current_scene := get_tree().current_scene
	if current_scene == null:
		return 1100.0
	var value: Variant = current_scene.get("pit_death_y")
	if typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT:
		return float(value)
	return 1100.0

# ── Movement ───────────────────────────────────────────────
# A held direction was relaunching the skis against the same stop every
# four ticks. Probe just above the snow, so a slope, jump or retreat stays
# free. Never latch the body: a lowered barrier clears on the next tick.
func _against_buffer() -> bool:
	if not is_on_floor() or velocity.y < 0 or is_zero_approx(velocity.x) or absf(velocity.x) > 80:
		return false
	var side := signf(velocity.x)
	var nose := global_transform.translated(Vector2.UP * 3.0)
	if not test_move(nose, Vector2(side * 1.75, 0), _ski_stop, 0.08):
		return false
	var wall := _ski_stop.get_collider()
	return wall is StaticBody2D and not wall is AnimatableBody2D and _ski_stop.get_normal().x * side < -0.97


func _handle_movement(delta: float) -> void:
	var input_dir: float = Input.get_axis("move_left", "move_right")
	_on_uphill = false
	# Dig in only after an intentional stop at a doorway. Passing through
	# a prompt, feathering the brake or jumping must never catch the skis.
	if not _station_brake and _brake_held and not input_dir and absf(velocity.x) < 12.0 and is_on_floor():
		var door := InteractionFocus.focused
		if is_instance_valid(door) and door.is_in_group("room_shortcut") and door.can_focus() \
				and can_take_trail_action() and door.is_inside_tree() and get_parent().is_ancestor_of(door):
			hold_at_station()
	# On a sloped doorstep, wait for an intentional push. A held steering
	# direction still carries straight through the first frame out of a lift.
	if _station_brake:
		# A sign or clasp can catch a skier already holding a direction.
		# Once centred, the next push is a fresh decision to ski away.
		if not input_dir:
			_station_push = 0.0
		var reading := _station_push == signf(input_dir) and is_instance_valid(_station_action) \
				and _station_action.is_visible_in_tree() and not _station_action.is_queued_for_deletion()
		if (input_dir and not reading) or _stagger_timer > 0.0 or Input.is_action_pressed("jump") \
				or Input.is_action_pressed("attack") or Input.is_action_pressed("skill"):
			_station_brake = false
		else:
			velocity.x = 0.0
			return
	if _lab_brake:
		if input_dir or _stagger_timer > 0 or Input.is_action_pressed("jump") or Input.is_action_pressed("attack") \
				or Input.is_action_pressed("skill") or Input.is_action_pressed("brake") or Input.is_action_pressed("interact"):
			_lab_brake = false
		else:
			_turn.clear()
			velocity.x = 0.0
			return

	if _stagger_timer > 0.0:
		if _brake_held:
			velocity.x = move_toward(velocity.x, 0.0, basic_brake_friction * delta)
		return
	var fn := get_floor_normal() if is_on_floor() else Vector2.UP
	if _brake_held or _carving_dash_timer > 0.0 or input_dir * _turn.incoming >= 0.0:
		_turn.unload()
	_turn.read(velocity.x, fn.x, _on_ice_surface)
	var counter := input_dir * _turn.incoming < 0.0
	if input_dir != 0:
		_facing = int(sign(input_dir))
	elif is_on_floor() and not _brake_held and _attack_visual_timer <= 0.0 \
			and _hurt_control_timer <= 0.0 and velocity.x * _facing < -walk_speed:
		# A short roll backwards is not a turn. Once the downhill run takes
		# over, the next neutral strike must match the direction on screen.
		_facing = -_facing

	# Spend this press on stopping. Holding or releasing it must never queue
	# a reverse dash, including when we are still finishing a forward one.
	var reverse_brake := _brake_held and (counter or (_on_ice_surface and velocity.x * input_dir < 0.0))
	if reverse_brake or (is_on_floor() and _brake_started and _carving_dash_timer > 0.0):
		_carving_dash_timer = 0.0
	elif _try_start_carving_dash(input_dir):
		return
	if _carving_dash_timer > 0.0:
		velocity.x = _carving_dash_dir * max(absf(velocity.x), SkillManager.carving_dash_speed())
		return

	# 动态技能加成
	var friction: float = ski_friction + SkillManager.parallel_friction_bonus()
	var accel: float = ski_accel + SkillManager.carving_accel_bonus()
	var speed_limit := trail_speed()
	if not is_on_floor() or _brake_held or counter or input_dir * fn.x >= -SkiTurn.SLOPE:
		_climb_time = 0.0
	var air_ctrl: float = air_friction + SkillManager.carving_air_control_bonus()
	var control_assist: float = _HURT_CONTROL_ASSIST_MULTIPLIER if _hurt_control_timer > 0.0 else 1.0
	var oath_turn_assist := turn_assist_accel * SnowOathManager.get_turn_assist_multiplier()
	oath_turn_assist *= 1.0 + EquipmentManager.refit_bonus(EquipmentManager.Slot.SNOWBOARD) * 0.01

	if is_on_floor():
		var slope_x := absf(fn.x)      # 0 = 平地，越大坡越陡
		
		if _brake_held and SkillManager.can_brake_on_ice():
			if _on_ice_surface and not SkillManager.carving_all_surface_brake():
				velocity.x = move_toward(velocity.x, 0.0, 690.0 * delta)
			else:
				if _on_ice_surface and _brake_started and absf(velocity.x) > 64.0:
					_spawn_snow_spray(maxf(0.45, get_snowflow_ratio()))
				velocity.x = 0.0
			return
		# Compute passive travel once: a light push on ice must never give
		# better braking than letting go, even on an uphill approach.
		var coast := velocity.x
		if slope_x > SkiTurn.SLOPE:
			coast += gravity * fn.x * SnowOathManager.get_downhill_accel_multiplier() * delta
		else:
			if _on_ice_surface:
				friction = 17.0
			if get_snowflow_ratio() >= SnowOathManager.get_snowflow_tier_one_ratio():
				friction *= SnowOathManager.get_tier_one_friction_multiplier()
			coast = move_toward(coast, 0.0, friction * delta)
			if absf(coast) < 6.0:
				coast = 0.0
		if counter and not _brake_held:
			var on_run := _hurt_control_timer <= 0.0 and fn.x * _turn.incoming > SkiTurn.SLOPE
			velocity.x = _turn.steer(velocity.x, coast, input_dir, accel * control_assist,
					oath_turn_assist * control_assist, delta, on_run)
			return

		if slope_x > SkiTurn.SLOPE:   # 在斜坡上
			if _brake_held:
				velocity.x = move_toward(
					velocity.x,
					0.0,
					(friction + basic_brake_friction * 0.72) * control_assist * delta
				)
				if absf(velocity.x) < 8.0:
					velocity.x = 0.0
				return
			if input_dir * fn.x < 0.0:
				_on_uphill = true
				# A sustained push helps long climbs, without speeding up fine adjustments.
				_climb_time += delta
				var gain := smoothstep(0.14,0.72,_climb_time)
				var grip := 1.24 if GameManager.has_story_flag("cirque_cloud_spurs") else 1.0
				var uphill_max: float = walk_speed * absf(fn.y) * lerpf(0.72,1.08*grip,gain)
				var uphill_accel := (accel * (0.72+0.32*gain) + oath_turn_assist * 0.45) * control_assist
				if SnowOathManager.is_equipped("pine_spur"):
					uphill_accel *= 1.18
				velocity.x = move_toward(velocity.x, input_dir * uphill_max, uphill_accel * delta)
			else:
				velocity.x = coast + input_dir * accel * 0.25 * control_assist * delta
				velocity.x = clampf(velocity.x, -speed_limit, speed_limit)
		else:
			# 平地：动量模型
			if _brake_held:
				velocity.x = move_toward(velocity.x, 0.0, (friction + basic_brake_friction) * control_assist * delta)
			elif input_dir != 0:
				var steering_accel := accel
				if velocity.x * input_dir < -20.0:
					steering_accel += oath_turn_assist
				velocity.x = move_toward(
					velocity.x,
					input_dir * speed_limit,
					steering_accel * control_assist * delta
				)
			else:
				velocity.x = coast
			velocity.x = clampf(velocity.x, -speed_limit, speed_limit)
		if _on_ice_surface and input_dir * coast > 0.0 and absf(velocity.x) < absf(coast):
			velocity.x = clampf(coast, -speed_limit, speed_limit)
	else:
		if input_dir != 0:
			# Leaning forward sets a minimum steering speed; it must not
			# multiply the speed carried off the lip again on every tick.
			var relative := velocity.x - air_drift
			var carried := minf(absf(relative), speed_limit)
			var air_target_speed := maxf(walk_speed * absf(input_dir), carried)
			var air_steering := air_ctrl * EquipmentManager.steering_multiplier()
			if relative * input_dir < -20.0:
				air_steering += oath_turn_assist * 0.48
			velocity.x = air_drift + move_toward(
				relative,
				signf(input_dir) * air_target_speed,
				air_steering * control_assist * delta
			)

func _skimming_lip(drop: float) -> bool:
	# A trailing boot can touch the lip again for one tick, even at walking speed.
	var allowance := 24.0 if absf(velocity.x) > 130.0 else 6.0
	return drop >= 0.0 and drop < allowance and velocity.y >= 0.0 and _current_anim_name in ["ski", "glide"]

func _update_fall_damage_state(was_on_floor: bool, on_floor_now: bool) -> void:
	if on_floor_now:
		_spring_jump = false
		if not was_on_floor:
			var descent := maxf(0.0, global_position.y - _airborne_peak_y)
			if descent > 12.0:
				# A ski skimming a lip needs a dusting of powder, not a full rebound.
				_landing_squash_timer = 0.0 if _skimming_lip(descent) else _LANDING_SQUASH_DURATION
				_landing_load = lerpf(0.18, 1.0, smoothstep(12, 235, descent))
				_spawn_snow_spray(_landing_load, true)
				if snow_underfoot:
					SoundManager.play_landing_snow(_landing_load)
					snow_contact.land(_underfoot(), descent)
				landed.emit(descent)
			_apply_fall_damage_if_needed(descent)
		_last_grounded_y = global_position.y
		_airborne_peak_y = global_position.y
		return
	if was_on_floor:
		_airborne_peak_y = minf(_last_grounded_y, global_position.y)
		return
	_airborne_peak_y = minf(_airborne_peak_y, global_position.y)

func travel_rescue_passage(at: Vector2) -> void:
	if is_traversing_depth():
		_finish_depth_passage()
	_place_in_passage(at)

func hold_at_station(action: CanvasItem = null) -> void:
	_station_brake = true
	_station_action = action
	_station_push = signf(Input.get_axis("move_left", "move_right")) if action else 0.0

func face_passage_exit(left: bool) -> void:
	_facing = -1 if left else 1
	_visuals.face(left)
	_skis.steer(_facing)

func _sync_held_brake() -> void:
	# Arriving with the brake down is not a new dash command.
	_brake_held = Input.is_action_pressed("brake")
	_brake_started = false

func _reset_ski_motion() -> void:
	_reset_tick = Engine.get_physics_frames()
	_helmet_contacts.clear()
	_collision_hit_set.clear()
	_gripping_until = -1
	_carried_rise = false
	snow_takeoff = false
	_station_brake = false
	_station_action = null
	_station_push = 0.0
	_clear_draw_step()
	trail_imprint.reset()
	snow_contact.reset()
	_parcel_moves.reset()
	_turn.clear()
	_wind_foot = Vector2.INF
	_wind_launch = Vector2.ZERO
	air_drift = 0.0
	_sync_held_brake()
	_on_ice_surface = false
	_climb_time = 0.0
	_carving_dash_timer = 0.0
	_hurt_control_timer = 0.0
	_stagger_timer = 0.0
	_flinch_timer = 0.0

func _place_in_passage(at: Vector2) -> void:
	_reset_ski_motion()
	wax_remaining = 0.0
	_fieldwork_remaining = 0.0
	_visuals.reset()
	_home_braking = 0.0
	_lab_brake = false
	_cancel_swing()
	_clear_edge()
	_spring_jump = false
	_air_kick = 0.0
	_skis.set_down = false
	_skis.steer(_facing)
	_jump_buffer_timer = 0.0
	_coyote_timer = 0.0
	_stride_phase = 0.0
	_settle_time = 0.0
	_brake_load = 0.0
	_landing_load = 0.0
	_landing_squash_timer = 0.0
	_jump_stretch_timer = 0.0
	global_position = at
	velocity = Vector2.ZERO
	_last_grounded_y = at.y
	_airborne_peak_y = at.y
	reset_physics_interpolation()

var aboard_balloon := false

func ride_basket(at: Vector2, returning: bool, seated: float, sway: float) -> void:
	const POSES := [0, 24, 1, 54, 5]
	if _visuals.current != "":
		_visuals.reset()
		_fieldwork_remaining = 0.0
	global_position = at
	sprite.flip_h = returning
	_skis.steer(-1 if returning else 1)
	sprite.frame = POSES[roundi(seated * (POSES.size()-1))]
	sprite.position = _visuals.rest
	sprite.rotation = sway
	sprite.scale = _BASE_SPRITE_SCALE
	_skis.visible = seated < 0.32
	_skis.pitch = 0.0

func is_traversing_depth() -> bool:
	return _depth_elapsed >= 0.0

func enter_depth_passage(mouth: Vector2, destination: Vector2, carriage: Node2D = null,
		park_on_arrival := false) -> bool:
	if is_traversing_depth() or _is_dead or not is_on_floor():
		return false
	_begin_passage(mouth, destination, false)
	_park_on_arrival = park_on_arrival
	if carriage:
		_depth_carriage = carriage
		carriage.board(self, mouth, destination)
	return true

func return_to_flag(destination: Vector2) -> void:
	if is_traversing_depth() or _is_dead: return
	_begin_passage(global_position + Vector2.DOWN * 98, destination, true)

func _begin_passage(mouth: Vector2, destination: Vector2, recovery: bool) -> void:
	_clear_draw_step()
	_flag_recovery = recovery
	_cancel_swing()
	_fieldwork_remaining = 0.0
	_nod_remaining = 0.0
	if anim: anim.pause()
	if not is_instance_valid(_passage_shade):
		var layer := CanvasLayer.new()
		layer.layer = 1
		add_child(layer)
		_passage_shade = ColorRect.new()
		_passage_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_passage_shade.color = Color("#0e1922")
		layer.add_child(_passage_shade)
		_passage_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_passage_shade.modulate.a = 0
	_passage_shade.show()
	_depth_elapsed = 0.0
	_depth_target = destination
	_depth_foot = to_local(mouth)
	_depth_start_rotation = sprite.rotation
	$Sprite2D/TwinSkis.pitch = 0.0
	_depth_start_scale = sprite.scale
	_visuals.reset()
	velocity = Vector2.ZERO
	_jump_buffer_timer = 0.0
	_carving_dash_timer = 0.0

# Doors use the snow height at their centre. On an incline the uphill edge of
# the rider's collider must clear the deck too, or one-way boards reject it.
func _seat_passage_exit(at: Vector2) -> Vector2:
	var probe := global_transform
	probe.origin = at + Vector2.UP * 14.0
	var contact := KinematicCollision2D.new()
	if test_move(probe, Vector2.DOWN * 15.0, contact) and contact.get_normal().y < -0.6:
		return probe.origin + contact.get_travel()
	return at

func _step_depth_passage(dt: float) -> void:
	var previous := _depth_elapsed
	var rate := 2.0 if _flag_recovery else 1.0
	if is_instance_valid(_depth_carriage):
		rate = _depth_carriage.RATE
	_depth_elapsed += dt * rate
	if previous < _DEPTH_IN and _depth_elapsed >= _DEPTH_IN:
		if not _flag_recovery:
			passage_covered.emit()
		_place_in_passage(_depth_target if _flag_recovery else _seat_passage_exit(_depth_target))
		# A missed flag starts airborne. Seat the skis while the screen is covered
		# so the first visible tick can accept a grounded push, not a second jump.
		if _flag_recovery: apply_floor_snap()
		get_parent()._refresh_room_membership()
		var cam := get_node("Camera2D") as Camera2D
		cam.reset_smoothing()
		cam.force_update_scroll()
	var entering := _depth_elapsed < _DEPTH_IN
	var t := _depth_elapsed/_DEPTH_IN if entering else (_depth_elapsed-_DEPTH_IN)/_DEPTH_OUT
	var depth := smoothstep(0.0,1.0,t) if entering else 1.0-smoothstep(0.0,1.0,t)
	_passage_shade.modulate.a = smoothstep(0.15,0.83,depth)
	var sole: Vector2 = Vector2.DOWN*$CollisionShape2D.shape.get_rect().end.y
	var foot := sole.lerp(_depth_foot+Vector2(7,-26) if entering else sole+Vector2(7,-26),depth)
	# Tuck into the passage, then open the stance in reverse on the far sill.
	var poses := [0, 24, 1, 31, 2, 32, 20]
	if _flag_recovery:
		poses = [6, 42, 4, 49, 3, 52, 5] if entering else [0, 24, 1, 31, 2, 32, 3]
	sprite.frame = poses[roundi(depth * 6)]
	sprite.scale = (_depth_start_scale if entering else _BASE_SPRITE_SCALE).lerp(_BASE_SPRITE_SCALE*0.46,depth)
	sprite.rotation = lerp_angle(_depth_start_rotation if entering else 0.0,-0.065*_facing,depth)
	var boot: Vector2 = Vector2.DOWN*(sprite.get_rect().position.y+Skis.CONTACT_ROW)*sprite.scale.y
	sprite.position = foot - boot.rotated(sprite.rotation)
	sprite.modulate.a = 1.0-smoothstep(0.40,1.0,depth)
	if is_instance_valid(_depth_carriage):
		_passage_shade.modulate.a = smoothstep(0.66, 0.98, depth)
		_depth_carriage.advance(entering, depth, sprite)
	if _depth_elapsed >= _DEPTH_IN+_DEPTH_OUT:
		_finish_depth_passage()

func _finish_depth_passage() -> void:
	_sync_held_brake()
	var arrived := _depth_elapsed >= _DEPTH_IN + _DEPTH_OUT
	_station_brake = arrived and _park_on_arrival
	_park_on_arrival = false
	if is_instance_valid(_depth_carriage):
		_depth_carriage.release(arrived)
		_depth_carriage = null
	if is_instance_valid(_passage_shade): _passage_shade.hide()
	_depth_elapsed = -1.0
	_flag_recovery = false
	sprite.modulate.a = 1.0
	sprite.scale = _BASE_SPRITE_SCALE
	sprite.rotation = 0.0
	sprite.position = _visuals.rest
	_coyote_timer = 0.0
	_visuals.reset()

func reach_for_keepsake(at: Vector2, gesture := "gather") -> void:
	if _is_dead or not is_on_floor() or is_traversing_depth() or _is_attacking or _flinch_timer>0.0:
		return
	_reach_dir = signf(at.x-global_position.x)
	if is_zero_approx(_reach_dir): _reach_dir = _facing
	_gesture = gesture
	_fieldwork_remaining = _visuals.gesture_duration(gesture)


# Suspended gear follows the free glove, including skin, flip and ski pitch.
# Refresh only while attached. A destroyed rig cannot strand the pose.
func ski_binding() -> Vector2:
	return to_global(sprite.position + _skis.contact())


func hold_bar() -> Vector2:
	_gripping_until = Engine.get_physics_frames() + 1
	if _current_anim_name == "grip" and sprite.frame == 7:
		return _visuals.glove()
	return global_position + Vector2(_facing * 15, -6)


func work_grip(gesture: String) -> Vector2:
	if _current_anim_name == gesture and _fieldwork_remaining > 0.0 and sprite.frame in [5,51,55,7]:
		return _visuals.glove()
	return Vector2.INF

# An offered keepsake is at shoulder height. Never crouch to the ground
# or turn an ongoing attack, jump or directional input into a gesture.
func _can_accept_keepsake() -> bool:
	return not _is_dead and is_on_floor() and not is_traversing_depth() and absf(velocity.x) < 20.0 \
			and not _is_attacking and _attack_visual_timer <= 0 and _flinch_timer <= 0 \
			and is_zero_approx(Input.get_axis("move_left","move_right")) and not Input.is_action_pressed("attack") \
			and not Input.is_action_pressed("skill") and not Input.is_action_pressed("jump")

func accept_keepsake(at: Vector2) -> bool:
	if not _can_accept_keepsake():
		return false
	_facing = -1 if at.x < global_position.x else 1
	_nod_remaining = _NOD_DURATION
	return true

func _apply_fall_damage_if_needed(fall_height: float) -> void:
	if fall_height <= fall_damage_height_threshold:
		return
	var damage: int = maxi(1, int((fall_height - fall_damage_height_threshold) / fall_damage_divisor) + fall_damage_base)
	damage = maxi(1, int(round(float(damage) * _FALL_DAMAGE_MULTIPLIER)))
	var fall_reduction: float = EquipmentManager.fall_damage_reduction()
	if fall_reduction > 0.0:
		damage = maxi(1, int(round(float(damage) * (1.0 - fall_reduction))))
	take_damage(damage, Vector2.ZERO, "坠落")

func _try_start_carving_dash(input_dir: float) -> bool:
	if TrailOptions.values.steady_brake: return false
	if not SkillManager.has_skill(SkillManager.Skill.CARVING):
		return false
	if _carving_dash_cooldown_timer > 0.0:
		return false
	if not _brake_started:
		return false
	# Brake reads held input. It can see the chord before the jump press
	# reaches the action buffer. Leave that charge for the takeoff.
	if _frost_edge and (Input.is_action_pressed("jump") or Input.is_action_just_pressed("jump")) and _can_spring():
		return false
	var dash_dir: float = signf(input_dir)
	if is_zero_approx(dash_dir):
		return false
	_clear_edge()
	_carving_dash_dir = dash_dir
	_carving_dash_timer = SkillManager.carving_dash_duration()
	_carving_dash_cooldown_timer = SkillManager.carving_dash_cooldown()
	velocity.x = dash_dir * max(absf(velocity.x), SkillManager.carving_dash_speed())
	return true

func _is_on_ice_surface() -> bool:
	return is_on_floor() and _on_ice_surface

# ── Helmet collision damage (头盔撞击) ─────────────────────
# 玩家不与敌人体发生物理碰撞，因此这里用前向近距离检测来结算冲撞伤害
var _collision_hit_set: Dictionary = {}
var _helmet_contacts: Dictionary[int, float] = {}
var _attack_held := false

const CONTACT_RULES := preload("res://scripts/systems/EnemyCombatRules.gd")
const PATROL_IMPACT := 20
const FULL_SPEED_IMPACT_BONUS := 8

# Evaluate contact on the same physics snapshot as the overlap. The rider can
# share a volume before reaching the same shelf or before an enemy reappears.
func brace_impact(at: Vector2) -> bool:
	if not can_take_trail_action() or not _parcel_moves.catch_impact(self, at):
		return false
	# Spend the press here. Carving must not consume the new edge on this tick.
	_brake_started = false
	_carving_dash_timer = 0.0
	_edge_planted = true
	edge_speed = maxf(edge_speed, max_ski_speed * 0.75)
	edge_time = edge_window()
	_spawn_snow_spray(0.72, true)
	SoundManager.play_ice_strike()
	return true


func _check_patrol_contacts() -> void:
	for body in $RiderContact.get_overlapping_bodies():
		if not is_instance_valid(body) or _contacted_patrols.has(body) or not body.is_in_group("enemy"):
			continue
		if body.is_queued_for_deletion() or body.get("_is_dead") or not body.is_visible_in_tree():
			continue
		if body.has_node("ArmoredBody"):
			continue
		if body.has_method("allows_patrol_contact") and not body.allows_patrol_contact():
			continue
		# The broad overlap list can lag one step behind a moving patrol.
		var core := body.get_node_or_null("CollisionShape2D") as CollisionShape2D
		var hull: CollisionShape2D = $RiderContact/Shape
		if core == null or core.disabled or not hull.shape.collide(hull.global_transform, core.shape, core.global_transform):
			continue
		if not CONTACT_RULES.share_lane(self, body):
			continue
		_contacted_patrols[body] = true
		if brace_impact(body.global_position):
			return
		var speed := smoothstep(walk_speed, max_ski_speed, absf(velocity.x))
		var damage := PATROL_IMPACT + 2 * GameManager.evolution_count + roundi(FULL_SPEED_IMPACT_BONUS * speed)
		take_damage(damage, body.global_position, "巡兵碰撞", RiderImpact.GRAZE, body)
		return

func _handle_body_collision(delta: float) -> void:
	# A helmet can connect one step before a cut is pressed. Track the
	# remaining pose time with the sign of travel. Losing speed on the
	# impact must not immediately rearm the same forward swing.
	if not _helmet_contacts.is_empty():
		for id in _helmet_contacts.keys():
			var left := move_toward(_helmet_contacts[id], 0.0, delta)
			if left == 0.0:
				_helmet_contacts.erase(id)
			else:
				_helmet_contacts[id] = left
	# Input can become held just before the buffer receives its press.
	# Reserve that one step, not the entire time the key is held.
	var down := Input.is_action_pressed("attack")
	var opening := down and not _attack_held and _cut_recovery() <= 0.0 and _stagger_timer <= 0.0
	_attack_held = down
	if not EquipmentManager.has_equipment(EquipmentManager.Slot.HELMET) or _crossing_pass():
		_collision_hit_set.clear()
		return
	var spd := absf(velocity.x)
	if spd < collision_speed_threshold:
		_collision_hit_set.clear()
		return
	var move_dir := signf(velocity.x)
	# The forward cut owns the pass from windup through contact. Otherwise
	# the helmet can land first and the blade hits the very same target.
	if is_zero_approx(move_dir) or (opening and _facing == move_dir) or (_is_attacking and _strike_facing == move_dir):
		return
	_helmet_query_shape.size = Vector2(helmet_collision_forward_range, helmet_collision_vertical_range)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _helmet_query_shape
	query.transform = Transform2D(0.0, global_position + Vector2(move_dir * (helmet_collision_forward_range * 0.5 + 16.0), 0.0))
	query.collide_with_bodies = true
	query.collide_with_areas = false
	query.collision_mask = 1 << 2
	query.exclude = [get_rid()]
	for result in get_world_2d().direct_space_state.intersect_shape(query, 16):
		var enemy: Node = result.get("collider")
		if not is_instance_valid(enemy):
			continue
		if not (enemy is Node2D):
			continue
		if _collision_hit_set.has(enemy):
			continue
		if not enemy.has_method("take_damage"):
			continue
		var enemy_pos: Vector2 = (enemy as Node2D).global_position
		var to_enemy: Vector2 = enemy_pos - global_position
		if to_enemy.x * move_dir < 0.0:
			continue
		if absf(to_enemy.x) > helmet_collision_forward_range:
			continue
		if absf(to_enemy.y) > helmet_collision_vertical_range or not CONTACT_RULES.share_lane(self, enemy):
			continue
		if _strike_facing == move_dir and _attack_visual_timer > 0.0 and _attack_hit_bodies.has(enemy):
			continue
		var dmg := int(float(attack_damage) * EquipmentManager.collision_damage_mult())
		var hit := Impact.new()
		if hit.land(enemy, global_position, Vector2(move_dir, 0), dmg):
			_collision_hit_set[enemy] = true
			if hit.damage > 0:
				_helmet_contacts[enemy.get_instance_id()] = move_dir * _ATTACK_POSE_DURATION
			hit.heavy = true
			Sparks.new().play(get_parent(), hit)

# ── Jump ───────────────────────────────────────────────────

var _double_jump_used: bool = false
# One grounded launch can meet a wind lip a few steps later. Keep its
# support and impulse even when both edges of a short tap arrived together.
# Air steering is relative to a moving launch surface. The carrier
# renews this drift each step while the rider is still in its slipstream.
var air_drift := 0.0
var _wind_foot := Vector2.INF
var _wind_launch := Vector2.ZERO

func _jump_contact() -> Vector2:
	var normal := get_floor_normal()
	var shape: Shape2D = $CollisionShape2D.shape
	var half := shape.get_rect().end
	if shape is CapsuleShape2D:
		return global_position + Vector2.DOWN * (half.y - shape.radius) - normal * shape.radius
	return global_position + Vector2(-signf(normal.x) * half.x, half.y)

func _can_spring() -> bool:
	# A downhill edge must settle first. A returned shot is already primed.
	return (_edge_planted or (_frost_edge and _brake_held)) and is_on_floor() \
		and _settle_time <= 0.26 and absf(velocity.x) <= 45.0 \
		and _attack_buffer_timer <= 0.0 and not _is_attacking

func _spring_from_edge() -> bool:
	if not _can_spring() or not Input.is_action_just_pressed("jump"):
		return false
	var steer := Input.get_axis("move_left","move_right")
	if absf(steer) < 0.5: return false
	var spring := max_ski_speed * 0.75 if _frost_edge else minf(edge_speed, max_ski_speed)
	velocity.x = signf(steer) * spring * 0.76
	_clear_edge()
	_settle_time = 0.0
	_spawn_snow_spray(0.55)
	return true

func _handle_jump() -> void:
	var cut := _jump_released()
	if is_on_floor() or velocity.y >= 0.0:
		_carried_rise = false
	if is_on_floor() or velocity.y >= 0.0 or Input.is_action_pressed("brake"):
		_wind_foot = Vector2.INF
	if is_on_floor():
		_double_jump_used = false
	if _jump_buffer_timer > 0.0:
		var blade_step := false
		if is_on_floor() or _coyote_timer > 0.0:
			snow_takeoff = is_on_floor()
			_spring_jump = _spring_from_edge()
			velocity.y = jump_force
			if is_on_floor() and not _spring_jump and _parcel_moves.skip_water(self):
				velocity.y *= 1.15
				_wind_foot = Vector2.INF
				_spawn_snow_spray(0.9)
			elif is_on_floor() and not Input.is_action_pressed("brake"):
				_wind_foot = _jump_contact()
				_wind_launch = velocity
			_jump_buffer_timer = 0.0
			_coyote_timer = 0.0
			_double_jump_used = false
			_jump_stretch_timer = _JUMP_STRETCH_DURATION
		elif _parcel_moves.leap():
			_wind_foot = Vector2.INF
			_spring_jump = false
			velocity.y = jump_force * 0.82
			_jump_buffer_timer = 0.0
			_jump_stretch_timer = _JUMP_STRETCH_DURATION
			blade_step = true
		elif SkillManager.can_double_jump() and not _double_jump_used:
			_wind_foot = Vector2.INF
			_spring_jump = false
			velocity.y = jump_force * 0.85   # 二段跳略低于第一跳
			_jump_buffer_timer = 0.0
			_double_jump_used = true
			if not _is_attacking and _attack_visual_timer <= 0.0 and _flinch_timer <= 0.0:
				_air_kick = _AIR_KICK_TIME
			_jump_stretch_timer = _JUMP_STRETCH_DURATION * 0.9
		# A tap released before landing and its release edge must only cut once.
		if _jump_buffer_timer == 0.0:
			_carried_rise = false
			if blade_step or (snow_underfoot and not _double_jump_used):
				SoundManager.play_player_jump()
			cut = cut or _tap_in_buffer
	if cut and not _carried_rise and velocity.y < -140.0:
		velocity.y *= _JUMP_RELEASE_MULTIPLIER
		_wind_launch.y *= _JUMP_RELEASE_MULTIPLIER

# ── Attack ─────────────────────────────────────────────────
func _handle_attack() -> void:
	if _attack_buffer_timer > 0.0 and _cut_recovery() <= 0.0:
		_attack_buffer_timer = 0.0
		_attack_timer = attack_cooldown
		_is_attacking = true
		_attack_visual_timer = _ATTACK_POSE_DURATION
		_riposte = _frost_edge
		_strike_speed = edge_speed
		_glide_cut = is_on_floor() and absf(velocity.x) > 160.0 and velocity.x * _facing > 0.0
		_clear_edge()
		attack_performed.emit(global_position, _strike_flow())
		_attack_hit_bodies.clear()
		_returned_ice = false
		_impact_at = -1.0
		_reply = RiderImpact.Reply.NORMAL
		_strike_facing = _facing
		_update_attack_hitbox()
		_blade_draw = _opening_draw()
		SoundManager.play_player_attack()
	if not _is_attacking:
		return
	var elapsed := _ATTACK_POSE_DURATION-_attack_visual_timer
	if elapsed >= _SWORD_END:
		attack_area.monitoring = false
		_is_attacking = false
		_riposte = false
		_strike_speed = 0.0
	elif elapsed >= _SWORD_START and not attack_area.monitoring:
		_update_attack_hitbox()
		attack_area.monitoring = true

# Only choose a drawing here. Damage and returns still need a live contact
# during the active window. Allow for about one step of closing distance.
func _opening_draw() -> BladeDraw:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = attack_collision.shape
	query.transform = attack_collision.global_transform
	query.collision_mask = attack_area.collision_mask
	query.collide_with_areas = true
	query.margin = 32.0
	var opening := BladeDraw.WIDE
	for result in get_world_2d().direct_space_state.intersect_shape(query, 8):
		var actor := result.collider as Node2D
		if actor is Area2D:
			actor = actor.get_parent() as FrostShot
		if actor == null or not actor.is_visible_in_tree():
			continue
		if actor is FrostShot:
			if _can_meet_ice(actor):
				return BladeDraw.HIGH
			continue
		if not actor.is_in_group("enemy"):
			continue
		if actor.has_method("has_solid_body") and not actor.has_solid_body():
			continue
		if (actor.global_position.x - global_position.x) * _strike_facing >= 0.0 and CONTACT_RULES.share_lane(self, actor):
			opening = BladeDraw.CLOSE
	return opening


func _draw_sword_ribbon() -> void:
	var phase := clampf(inverse_lerp(_SWORD_START, _SWORD_END, _swing_drawing_time()), 0, 1)
	var elapsed := _ATTACK_POSE_DURATION - _attack_visual_timer - _impact_at if _impact_at >= 0.0 else -1.0
	_fx.draw_blade(phase, _strike_facing, _riposte or _strike_speed > 0.0, elapsed, _impact_point)

func _end_attacks() -> void:
	_cancel_swing()
	# Deferred contacts ignore queued shots, even on the last physics tick.
	get_tree().call_group(Impact.IN_FLIGHT, &"queue_free")

func _cancel_swing() -> void:
	_glide_cut = false
	_riposte = false
	_reply = RiderImpact.Reply.NORMAL
	_strike_speed = 0.0
	_is_attacking = false
	_attack_buffer_timer = 0.0
	_attack_visual_timer = 0.0
	_impact_at = -1.0
	_attack_hit_bodies.clear()
	attack_area.set_deferred("monitoring", false)
	_fx.ribbon.hide()

func _can_meet_ice(ball: FrostShot) -> bool:
	if ball.returned or ball.is_queued_for_deletion():
		return false
	var axis := Vector2(_strike_facing, 0).rotated(attack_area.global_rotation)
	return axis.dot(ball.direction) <= -0.45 and axis.dot(ball.global_position - global_position) >= 17.0 \
		and CONTACT_RULES.share_lane(self, ball)


# One incoming shot per cut. The return follows the shot's actual path;
# neither the shooter nor a target behind the player is auto-selected.
func _meet_ice(area: Area2D) -> void:
	if _returned_ice or not _is_attacking or not attack_area.monitoring:
		return
	var ball := area.get_parent() as FrostShot
	if ball == null or not _can_meet_ice(ball):
		return
	ball.send_back(attack_damage)
	_returned_ice = true
	# The next input chooses a quick cut or a planted spring. Finish the
	# current hit window first, and never replace stored downhill speed.
	if edge_speed == 0.0:
		_frost_edge = true
		edge_time = edge_window()
	meet_steel(ball.global_position, ball.direction, ball.reply)


func meet_steel(point: Vector2, outgoing := Vector2.ZERO, reply := RiderImpact.Reply.NORMAL) -> void:
	var hit := Impact.new()
	hit.kind = Impact.Kind.ANSWER
	hit.direction = outgoing if outgoing != Vector2.ZERO else Vector2(_strike_facing, 0).rotated(attack_area.global_rotation)
	hit.heavy = true
	hit.point = point
	_meet_blade(hit, reply)
	Sparks.new().play(get_parent(), hit)


func _try_hit_attack_body(id: int) -> void:
	var body := instance_from_id(id) as Node2D
	if not _is_attacking or not attack_area.monitoring or body == null:
		return
	if _helmet_contacts.get(id, 0.0) * _strike_facing > 0.0:
		return
	if _attack_hit_bodies.has(body) or not CONTACT_RULES.share_lane(self, body):
		return
	var hit := Impact.new()
	var axis := Vector2(_strike_facing, 0).rotated(attack_area.global_rotation)
	# A lethal cut can change the opponent's form before the sword recovers.
	var reply: int = body.blade_reply() if body.has_method("blade_reply") else RiderImpact.Reply.NORMAL
	var behind := false
	if body.is_in_group("purse_watch"):
		var looking: float = body.face if "face" in body else body._facing_dir
		behind = (global_position.x - body.global_position.x) * looking < -12.0
	if not hit.land(body, global_position, axis, _get_attack_damage_value(), _strike_flow()):
		return
	# Holding the brake through a banked cut digs the edges in on contact.
	# It does not grant invulnerability or slow a ride-by with the brake up.
	if _attack_hit_bodies.is_empty() and _brake_held and _strike_speed > 0.0 \
			and is_on_floor() and velocity.x * _strike_facing > 0.0:
		velocity.x *= 0.24
	_attack_hit_bodies[body] = true
	if EquipmentManager.has_equipment(EquipmentManager.Slot.HELMET):
		_collision_hit_set[body] = true
	hit.heavy = _strike_speed > 0.0 or _strike_flow() >= SnowOathManager.get_snowflow_tier_two_ratio()
	if hit.damage > 0 and hit.kind != Impact.Kind.ARMOUR and not is_on_floor():
		_parcel_moves.find_foothold()
	if hit.damage > 0 and hit.kind != Impact.Kind.ARMOUR and body.is_in_group("trail_patrol"):
		if behind:
			back_cut.emit(body)
		var carry := maxf(_strike_speed, absf(velocity.x))
		if carry >= max_ski_speed * SnowOathManager.get_snowflow_tier_one_ratio():
			_frost_edge = false
			edge_speed = maxf(edge_speed, minf(carry, max_ski_speed))
			edge_time = maxf(edge_time, edge_window())
	if hit.damage > 0 and hit.kind != Impact.Kind.ARMOUR and _ember_cooldown <= 0 \
			and hp > 0 and hp < max_hp and SnowOathManager.is_equipped("ember_knot"):
		_ember_cooldown = 2.0
		GameManager.heal(3)
	if hit.damage > 0 and _apply_melee_chain_posture(body, hit.damage):
		hit.kind = Impact.Kind.BREAK
	_meet_blade(hit, reply)
	if body.has_node("KeeperThaw"):
		_impact_pause = preload("res://scripts/effects/KeeperThaw.gd").HOLD
	Sparks.new().play(get_parent(), hit)
	Achievements.on_cut(hit, _strike_speed > 0.0, _attack_hit_bodies.size())

func _apply_melee_chain_posture(body: Node, health_damage: int) -> bool:
	if not SnowOathManager.is_equipped("frost_break_spike"):
		_melee_chain_count = 0
		_melee_chain_timer = 0.0
		return false
	if _melee_chain_timer <= 0.0:
		_melee_chain_count = 0
	_melee_chain_count += 1
	_melee_chain_timer = 1.2
	if _melee_chain_count < 3:
		return false
	_melee_chain_count = 0
	var posture_damage := maxi(1, int(round(
		float(health_damage) * (SnowOathManager.get_third_hit_posture_multiplier() - 1.0)
	)))
	return body.has_method("take_posture_damage") and body.take_posture_damage(posture_damage, global_position)

# ── Sprite flip + 动画状态机 ──────────────────────────────
func _update_sprite(delta: float) -> void:
	_skis.read_bank(self, $CollisionShape2D.shape.get_rect().end, delta)
	_skis.loaded = _can_spring()
	var heading := _skis.heading
	if not is_zero_approx(velocity.x):
		heading = int(signf(velocity.x))
	elif not _brake_held and _turn.pressure == 0.0:
		heading = _facing
	_skis.steer(heading, _turn.pressure, delta)
	if _fieldwork_remaining > 0.0 and (not is_on_floor() or absf(velocity.x) >= 48.0 or
			_is_dead or _flinch_timer > 0.0 or _attack_visual_timer > 0.0):
		_fieldwork_remaining = 0.0
	var visual_input := Input.get_axis("move_left", "move_right")
	var may_turn := is_on_floor() and not _is_dead and _flinch_timer <= 0 and _attack_visual_timer <= 0 \
			and (not is_zero_approx(visual_input) or _current_anim_name == "pivot") \
			and _landing_squash_timer <= 0 and _fieldwork_remaining <= 0 and not _brake_held
	var turning := _visuals.turning(_get_visual_facing() < 0, may_turn, delta)
	var is_turning_against_momentum := _turn.pressure > 0.0 or (absf(velocity.x) > 64.0 \
			and visual_input * velocity.x < 0.0)
	# A second push can arrive before the first jump has even reached its apex.
	if is_on_floor() or _is_attacking or _attack_visual_timer > 0.0 or _flinch_timer > 0.0 or _is_dead:
		_air_kick = 0.0
	# 优先级：dead > hurt > attack > jump > ski > idle
	if _is_dead:
		_play_anim("dead", delta)
	elif _flinch_timer > 0.0 and not _is_attacking:
		_play_anim("hurt", delta)
	elif _is_attacking or _attack_visual_timer > 0.0:
		_play_anim("attack", delta)
	elif not is_on_floor():
		if _gripping_until >= Engine.get_physics_frames():
			_play_anim("grip", delta)
		elif _air_kick > 0.0:
			_play_anim("jump_again",delta)
		elif _skimming_lip(global_position.y - _airborne_peak_y):
			_play_anim(_current_anim_name, delta)
		elif velocity.y >= 70:
			_play_anim("fall_fast" if _current_anim_name in ["jump_fast","fall_fast"] else "fall",delta)
		else:
			var lift := _current_anim_name
			if not lift.begins_with("jump"):
				if _spring_jump: lift = "jump_edge"
				elif lift == "idle": lift = "jump_idle"
				elif lift == "ski": lift = "jump_fast"
				else: lift = "jump"
			_play_anim(lift,delta)
	elif _landing_squash_timer > 0.0:
		var landing := _current_anim_name
		if not landing.begins_with("land"):
			landing = "land_fast" if absf(velocity.x)>210 else "land"
		_play_anim(landing,delta)
	elif _fieldwork_remaining > 0.0:
		_play_anim(_gesture, delta)
	elif turning:
		pass
	elif is_turning_against_momentum or (_brake_held and _carving_dash_timer <= 0.0 and
			(absf(velocity.x) > 16.0 or _settle_time > 0.0)):
		_play_anim("brake", delta)
	elif _current_anim_name == "brake":
		# Don't deepen a tap into a seated stop after the brake was released.
		_play_anim("unbrace" if sprite.frame == 5 else "rise", delta)
	elif _current_anim_name == "unbrace" and sprite.frame in [5,54]:
		_play_anim("unbrace", delta)
	elif absf(velocity.x) > 20.0:
		if _on_uphill and _climb_time >= 0.06 and absf(velocity.x) <= walk_speed * 1.32:
			_play_anim("run", delta)   # 上坡走路动画
		else:
			_play_anim("ski" if absf(velocity.x)>210 or (_current_anim_name=="ski" and absf(velocity.x)>155) else "glide", delta)
	elif _current_anim_name == "hurt":
		_play_anim("rise" if sprite.frame == 1 else "unbrace", delta)
	elif _current_anim_name == "attack":
		_play_anim("sheathe", delta)
	elif _current_anim_name in ["land", "land_fast", "glide", "run", "ski"]:
		_play_anim("rise", delta)
	elif _current_anim_name in ["rise", "unbrace", "sheathe"] and anim and anim.is_playing():
		_play_anim(_current_anim_name, delta)
	else:
		_play_anim("idle", delta)
	_rest_phase = fmod(_rest_phase + delta * 2.8, TAU) if _current_anim_name == "idle" else 0.0
	_visuals.settle(delta, _fieldwork_remaining if _current_anim_name == _gesture else 0.0)
	if _wrap:
		_place_wrap()
	if not is_on_floor():
		_skis.approach_landing(self,delta)
	var edge := -0.075 if _current_anim_name in ["brake","pivot"] else (lerpf(0.06,0.01,smoothstep(-300,360,velocity.y)) if not is_on_floor() else 0.0)
	var tuck := sin(PI * _air_kick / _AIR_KICK_TIME)
	var response := _reply_weight()
	edge += response.z - 0.065 * _skis.roll
	_skis.bank = lerpf(_skis.bank,edge + 0.21*tuck,1.0-exp(-(15.0+6.0*tuck)*delta))
	_update_sprite_motion_pose(tuck, response)


func _reply_weight() -> Vector3:
	if _reply == RiderImpact.Reply.NORMAL or _attack_visual_timer <= 0.0:
		return Vector3.ZERO
	var elapsed := _ATTACK_POSE_DURATION - _attack_visual_timer - _impact_at
	var pressure := smoothstep(0.0, 0.046, elapsed) * smoothstep(0.0, 0.096, _attack_visual_timer)
	var weight: Vector3 = RiderImpact.WEIGHT[_reply]
	if _reply == RiderImpact.Reply.RETURN:
		var lift := smoothstep(0.045, 0.12, elapsed)
		weight = weight.lerp(Vector3(0.13, -0.07, 0.055), lift)
	return weight * pressure

func _play_anim(anim_name: String, delta: float = 0.0) -> void:
	var age := _swing_drawing_time() if anim_name == "attack" else 0.0
	var finish := -1
	if anim_name == "attack" and _reply != RiderImpact.Reply.NORMAL and not _is_attacking:
		var poses: Array = RiderImpact.GLIDE_FINISH[_reply] if _glide_cut else RiderImpact.FINISH[_reply]
		var t := 1.0 - _attack_visual_timer / (_ATTACK_POSE_DURATION - _SWORD_END)
		finish = poses[clampi(int(t * poses.size()), 0, poses.size() - 1)]
	elif anim_name == "attack" and _glide_cut:
		# The low blade follows the same contact and hit-stop clock as a standing cut.
		const SLIDE := [66,67,68,78,79,80,81,69,82,70,83,71,72,77]
		const KEYS := [0.0,0.015,0.032,0.048,0.064,0.08,0.096,0.112,0.145,0.161,0.182,0.20,0.224,0.255]
		finish = SLIDE[clampi(KEYS.bsearch(age,false)-1,0,SLIDE.size()-1)]
	_visuals.play(anim_name, delta, get_snowflow_ratio(), age, finish)

func _get_visual_facing() -> int:
	if _stagger_timer > 0.0:
		return _hit_facing
	if _attack_visual_timer>0:
		return _strike_facing
	if _fieldwork_remaining > 0.0:
		return int(_reach_dir)
	return _facing

func _update_sprite_motion_pose(tuck: float, response := Vector3.ZERO) -> void:
	if sprite == null or _is_dead:
		return
	var target_rotation: float = 0.0
	var target_scale: Vector2 = _BASE_SPRITE_SCALE
	var target_position := _visuals.rest
	var speed_ratio: float = get_snowflow_ratio()
	var travel_dir: float = signf(velocity.x)
	if is_zero_approx(travel_dir):
		travel_dir = float(_get_visual_facing())

	if is_on_floor():
		target_rotation += travel_dir * speed_ratio * 0.045
		target_scale.y *= 1.0 - speed_ratio*(0.014+0.013*cos(_stride_phase))
		target_rotation += clampf(_skis.bank_angle*0.52,-0.32,0.32)
		target_scale.y *= 1.0 - 0.055 * _skis.roll
		if _current_anim_name == "brake":
			var bite := maxf(speed_ratio, _brake_load * smoothstep(0.0, 0.10, _settle_time))
			target_rotation -= travel_dir * (0.04 + 0.07 * bite)
			target_scale.x *= 1.02 + 0.035 * bite
			target_scale.y *= 0.975 - 0.055 * bite
			target_position.x -= travel_dir * bite * 3.6
		elif _current_anim_name == "idle":
			target_scale.y *= 1.0 + 0.012 * sin(_rest_phase)
			target_rotation += travel_dir * 0.008 * sin(_rest_phase * 2.0)
			if _nod_remaining > 0.0:
				var nod := sin(PI*_nod_remaining/_NOD_DURATION)
				target_rotation += _facing*nod*0.105
				target_position.x += _facing*nod*3.5
				target_scale.y *= 1.0-0.04*nod
	else:
		target_rotation += travel_dir * clampf(velocity.y / 1200.0, -0.055, 0.075)
		target_scale.x *= 0.98
		target_scale.y *= 1.025
		target_position.y -= 1.2
		if tuck > 0.0:
			target_rotation -= travel_dir * 0.24 * tuck
			target_scale.y *= 1.0 - 0.12 * tuck
			target_scale.x *= 1.0 + 0.025 * tuck
			target_position.y -= 4.0 * tuck

	if _jump_stretch_timer > 0.0:
		var jump_weight: float = _jump_stretch_timer / _JUMP_STRETCH_DURATION
		target_scale.x *= lerpf(1.0, 0.92, jump_weight)
		target_scale.y *= lerpf(1.0, 1.12, jump_weight)
		target_position.y -= 3.0 * jump_weight

	if _landing_squash_timer > 0.0:
		var land_weight := _landing_load * smoothstep(0.0, 0.12, _landing_squash_timer)
		target_scale.x *= 1.0 + 0.12 * land_weight
		target_scale.y *= 1.0 - 0.14 * land_weight
		target_position.y += 3.2 * land_weight
		target_rotation *= 1.0 - 0.45 * land_weight

	if snow_contact.shoulder > 0.0 and is_on_floor():
		target_rotation -= signf(velocity.x) * snow_contact.shoulder * 0.13
		target_scale.y *= 1.0 - snow_contact.shoulder * 0.09
	if _attack_visual_timer > 0.0:
		var attack_weight := _EDGE_SETTLE.sample(1.0-_attack_visual_timer / _ATTACK_POSE_DURATION)
		var phase := _swing_drawing_time() / _ATTACK_POSE_DURATION
		var lean := -0.068*(1.0-smoothstep(0.06,0.28,phase)) + 0.14*sin(PI*smoothstep(0.15,0.94,phase))
		if _impact_at >= 0.0:
			var elapsed := _ATTACK_POSE_DURATION - _attack_visual_timer - _impact_at
			var pressure := 1.0 - smoothstep(_impact_pause, _impact_pause + 0.072, elapsed)
			lean += _impact_lean * pressure
			target_scale.y *= 1.0 - 0.039 * pressure
		lean += response.x
		target_scale.y *= 1.0 - response.y
		target_rotation += _strike_facing * lean
		target_position.x += _strike_facing * (38.0*lean+2.0*attack_weight)
		target_scale.x *= 1.0 + 0.025 * attack_weight

	if _flinch_timer > 0.0:
		var progress := 1.0 - _flinch_timer / float(RiderImpact.RECOIL[_hit_weight])
		var recoil: float = (1.0-smoothstep(0.08,1.0,progress)) * [0.045,0.12,0.22][_hit_weight]
		target_rotation -= _push_dir * recoil
		target_position.x += _push_dir * recoil * 18.0
		target_scale.y *= 1.0 - recoil * 0.39
	if _fieldwork_remaining > 0.0 and _current_anim_name == _gesture:
		var t := 1.0 - _fieldwork_remaining / _visuals.gesture_duration(_gesture)
		var reach := sin(PI*t)
		var sink := reach
		match _gesture:
			"haul":
				reach = sin(TAU*t)
				sink = smoothstep(0.2, 0.6, t) * (1.0 - smoothstep(0.7, 1.0, t))
			"turn":
				sink = reach * (0.55 - cos(TAU*t) * 0.65)
			"fit":
				sink = -reach * 0.25
		target_rotation += _reach_dir * reach * 0.14
		target_position.x += _reach_dir * reach * 7.0
		target_scale.y *= 1.0 - 0.12*sink

	sprite.rotation = lerp_angle(sprite.rotation, target_rotation, _VISUAL_ROTATION_LERP)
	sprite.scale = sprite.scale.lerp(target_scale, _VISUAL_SCALE_LERP)
	sprite.position = sprite.position.lerp(target_position, _VISUAL_OFFSET_LERP)
	_register_board_contact()

func _register_board_contact() -> void:
	if not _is_dead and is_on_floor() and not is_traversing_depth():
		_visuals.plant()

func _update_environment_feedback(on_floor_now: bool) -> void:
	var speed_ratio := get_snowflow_ratio()
	var is_braking := (_brake_held or _turn.pressure > 0.0) and absf(velocity.x) > 16.0
	SoundManager.update_player_motion(speed_ratio, is_braking, on_floor_now and snow_underfoot)
	if not snow_underfoot or not on_floor_now or _snow_spray_timer > 0.0:
		return
	var speed := absf(velocity.x)
	if speed < _SNOW_SPRAY_MIN_SPEED and not is_braking:
		return
	var strength := clampf(speed / maxf(max_ski_speed, 1.0), 0.16, 1.0)
	if _on_uphill and not is_braking:
		strength *= 0.46
	if is_braking:
		strength = minf(strength + 0.28, 1.25)
	elif snow_contact.surface == SnowPatch.POWDER:
		strength = minf(strength + 0.42, 1.15)
	elif snow_contact.surface == SnowPatch.TRACK:
		strength *= 0.46
	_spawn_snow_spray(strength, false)
	_snow_spray_timer = lerpf(0.13, 0.045, clampf(strength, 0.0, 1.0))

func _spawn_snow_spray(strength: float, burst: bool = false) -> void:
	if snow_underfoot:
		var sweeping := _turn.pressure > 0.0
		_fx.spray(strength, burst, _grade(), _facing, _brake_held or sweeping, _on_ice_surface)
		if not burst and (sweeping or (_on_ice_surface and _brake_held)) and absf(velocity.x) > 16.0:
			_fx.edge_marks(_skis.foot_y, _grade(), _on_ice_surface, SkillManager.has_skill(SkillManager.Skill.CARVING))

func _ensure_oath_detection_ring() -> void:
	if _oath_detection_ring != null:
		return
	_oath_detection_ring = Line2D.new()
	_oath_detection_ring.name = "SnowLampPulse"
	_oath_detection_ring.width = 2.2
	_oath_detection_ring.default_color = Color(0.72, 0.96, 1.0, 0.52)
	_oath_detection_ring.closed = true
	_oath_detection_ring.z_index = 14
	var points := PackedVector2Array()
	for index in range(36):
		var angle := TAU * float(index) / 36.0
		points.append(Vector2(cos(angle), sin(angle)) * 34.0)
	_oath_detection_ring.points = points
	_oath_detection_ring.visible = false
	add_child(_oath_detection_ring)

func _update_oath_detection_pulse(delta: float) -> void:
	if _oath_detection_ring == null:
		return
	var radius := SnowOathManager.get_hidden_pulse_radius()
	if radius <= 0.0:
		_oath_target_nearby = false
		_oath_detection_ring.visible = false
		return
	_oath_detection_timer = maxf(_oath_detection_timer - delta, 0.0)
	if _oath_detection_timer <= 0.0:
		_oath_detection_timer = 0.18
		_oath_target_nearby = _has_hidden_oath_target_within(radius)
	_oath_detection_ring.visible = _oath_target_nearby
	if not _oath_target_nearby:
		return
	var pulse := (sin(float(Time.get_ticks_msec()) * 0.006) + 1.0) * 0.5
	_oath_detection_ring.scale = Vector2.ONE * lerpf(0.90, 1.24, pulse)
	_oath_detection_ring.modulate.a = lerpf(0.24, 0.68, pulse)

func _has_hidden_oath_target_within(radius: float) -> bool:
	for cache in get_tree().get_nodes_in_group("hidden_cache"):
		if cache is Node2D and not bool(cache.get("_opened")) \
				and global_position.distance_to((cache as Node2D).global_position) <= radius:
			return true
	for story_point in get_tree().get_nodes_in_group("story_point"):
		if story_point is Node2D and story_point.has_method("is_unread") \
				and bool(story_point.call("is_unread")) \
				and global_position.distance_to((story_point as Node2D).global_position) <= radius:
			return true
	return false

# Hold the illustrated wrist, not the input window, the slope or the opponent.
func _meet_blade(hit: Impact, reply := RiderImpact.Reply.NORMAL) -> void:
	if _impact_at >= 0.0:
		return
	_impact_at = _ATTACK_POSE_DURATION - _attack_visual_timer
	_reply = RiderImpact.Reply.REBOUND if hit.kind == Impact.Kind.ARMOUR else reply
	_impact_point = hit.point
	if _blade_draw == BladeDraw.WIDE:
		_blade_draw = BladeDraw.CLOSE
		_play_anim("attack")
	match hit.kind:
		Impact.Kind.ARMOUR:
			_impact_pause = 0.038
			_impact_lean = -0.19
		Impact.Kind.ANSWER, Impact.Kind.BREAK:
			_impact_pause = 0.046
			_impact_lean = 0.14
		_:
			_impact_pause = 0.032 if hit.heavy else 0.020
			_impact_lean = 0.092 if hit.heavy else 0.057


# A close cut starts at the shoulder and meets the target blade-first.
# Keep the full wind-up on open snow, and rejoin it by the follow-through.
func _swing_drawing_time() -> float:
	var age := _swing_pose_time()
	if _blade_draw == BladeDraw.WIDE or age >= _SWORD_END:
		return age
	const FORWARD := 0.13
	if age < _SWORD_START:
		return lerpf(0.028, FORWARD, age / _SWORD_START)
	# Catch the return with the blade still out, rather than drawing the
	# downward follow-through and snapping the wrist back up on the next tick.
	if _reply in [RiderImpact.Reply.RETURN, RiderImpact.Reply.LIFT, RiderImpact.Reply.REBOUND]:
		return lerpf(FORWARD, 0.144, inverse_lerp(_SWORD_START, _SWORD_END, age))
	# Across a steep chute a shot may enter high and late. Stay level
	# until the follow-through, without extending the live overlap.
	if _blade_draw == BladeDraw.HIGH:
		const LEVEL_UNTIL := 0.155
		if age < LEVEL_UNTIL:
			return lerpf(FORWARD, 0.144, inverse_lerp(_SWORD_START, LEVEL_UNTIL, age))
		return lerpf(0.144, _SWORD_END, inverse_lerp(LEVEL_UNTIL, _SWORD_END, age))
	return lerpf(FORWARD, _SWORD_END, inverse_lerp(_SWORD_START, _SWORD_END, age))


func _swing_pose_time() -> float:
	var age := _ATTACK_POSE_DURATION - _attack_visual_timer
	if _impact_at < 0.0:
		return age
	var lag := minf(_impact_pause, maxf(0.0, age - _impact_at))
	return age - lag * (1.0 - smoothstep(_impact_at + _impact_pause, _ATTACK_POSE_DURATION, age))

# ── Signals ───────────────────────────────────────────────
signal respawn_countdown(seconds_left: int)
signal respawned
# ── Hit / Death ────────────────────────────────────────────
# An exit that already owns the rider must not send zero health through
# the fade. The old rider's death tween would be freed with the map.
func _crossing_pass() -> bool:
	return SceneManager.is_transitioning() or get_tree().has_group("victory_sequence")

func take_damage(amount: int, hit_source_position: Vector2 = Vector2.ZERO, source_name: String = "", weight: int = RiderImpact.LIGHT, contact_body: Node = null) -> void:
	if GameManager.developer_mode_enabled and GameManager.developer_invulnerable: return
	if _invincible_timer > 0.0 or _is_dead or is_traversing_depth() or aboard_balloon or _crossing_pass():
		return
	_station_brake = false
	_parcel_moves.interrupt()
	var final_damage: int = _get_incoming_damage_value(amount, source_name)
	_last_damage_source = source_name if not source_name.strip_edges().is_empty() else "未知伤害"
	var before := GameManager.player_hp
	GameManager.take_damage(final_damage)
	hp = GameManager.player_hp
	_hit_facing = _get_visual_facing()
	# A graze can spoil a turn without stopping the downhill run.
	_turn.unload()
	_hit_weight = RiderImpact.GRAZE if hit_source_position == Vector2.ZERO else weight
	_push_dir = signf(global_position.x-hit_source_position.x) if hit_source_position != Vector2.ZERO else 0.0
	if hit_source_position != Vector2.ZERO and is_zero_approx(_push_dir):
		_push_dir = -float(_hit_facing)
	_stagger_timer = RiderImpact.STAGGER[_hit_weight]
	if _stagger_timer > 0.0:
		_clear_edge()
		if _is_attacking:
			_attack_timer = minf(_attack_timer, _stagger_timer)
		var pending_attack := _attack_buffer_timer
		_cancel_swing()
		_attack_buffer_timer = pending_attack
		_carving_dash_timer = 0.0
	_invincible_timer = invincible_duration
	_flinch_timer = RiderImpact.RECOIL[_hit_weight]
	_hurt_control_timer = _HURT_CONTROL_ASSIST_TIME + SnowOathManager.get_hit_control_recovery_bonus()
	_log_damage_source(before - hp, hit_source_position, source_name)
	PlaytestTelemetry.record_hit(_last_damage_source, before - hp, contact_body, amount, final_damage)

	# 空中受击时刷新坠落峰值高度，避免累计从更高处起算的坠落伤害
	if not is_on_floor():
		_airborne_peak_y = global_position.y

	if hit_source_position != Vector2.ZERO:
		_apply_damage_knockback()
	SoundManager.play_player_hurt()
	_update_hit_tint()

	if GameManager.player_hp <= 0:
		die()

# Exposure is attrition, not an attack. It neither grants combat immunity nor breaks a swing.
func lose_warmth(amount: int) -> void:
	if GameManager.developer_mode_enabled and GameManager.developer_invulnerable: return
	if _is_dead or is_traversing_depth() or aboard_balloon or amount <= 0 or _crossing_pass():
		return
	_last_damage_source = "寒冷区域"
	var before := GameManager.player_hp
	GameManager.take_damage(amount)
	hp = GameManager.player_hp
	_log_damage_source(before - hp, Vector2.ZERO, _last_damage_source)
	PlaytestTelemetry.record_hit(_last_damage_source, before - hp)
	if hp <= 0: die()

func _get_incoming_damage_value(amount: int, source_name: String) -> int:
	var final_damage: int = amount
	if _is_collision_damage_source(source_name):
		var reduction: float = EquipmentManager.collision_damage_reduction()
		if reduction > 0.0:
			final_damage = maxi(1, int(round(float(amount) * (1.0 - reduction))))
	if final_damage > 0 and source_name not in ["坠落", "寒冷区域"]:
		final_damage = maxi(1, final_damage - EquipmentManager.refit_bonus(EquipmentManager.Slot.SUIT))
	return final_damage

func _is_collision_damage_source(source_name: String) -> bool:
	return source_name.contains("碰撞") or source_name.contains("冲撞")

func _apply_damage_knockback() -> void:
	var equipment_mult: float = EquipmentManager.knockback_received_multiplier()
	var impulse := knockback_force * float(RiderImpact.IMPULSE[_hit_weight]) * equipment_mult
	velocity.x = clampf(velocity.x*float(RiderImpact.RETAIN[_hit_weight])+_push_dir*impulse, -max_ski_speed, max_ski_speed)
	# Air hits soften a descent; they never restart a jump or bounce a grounded skier.
	if not is_on_floor() and velocity.y > 0.0:
		velocity.y = maxf(0.0, velocity.y + knockback_vertical_force * float(RiderImpact.IMPULSE[_hit_weight]))

func _log_damage_source(amount: int, hit_source_position: Vector2, source_name: String) -> void:
	if not log_damage_sources:
		return
	var scene_name: String = get_tree().current_scene.name if get_tree().current_scene != null else "UnknownScene"
	var source_label: String = source_name if not source_name.is_empty() else "未知来源"
	var source_pos_text: String = "n/a"
	if hit_source_position != Vector2.ZERO:
		source_pos_text = "(%.1f, %.1f)" % [hit_source_position.x, hit_source_position.y]
	print("[PlayerDamage] scene=", scene_name,
		" source=", source_label,
		" amount=", amount,
		" hp=", hp, "/", max_hp,
		" player_pos=", global_position,
		" source_pos=", source_pos_text)

func die(fell_into_pit: bool = false) -> void:
	if _is_dead:
		return
	_reset_ski_motion()
	_is_dead = true
	sprite.self_modulate = Color.WHITE
	_end_attacks()
	_visuals.reset()
	_play_anim("dead")
	PlaytestTelemetry.record_death("坠入深坑" if fell_into_pit else _last_damage_source, global_position)
	GameManager.begin_death_retry_state()
	
	print("[Player] die() - Checking equipment:")
	var items := EquipmentManager.get_equipped_items()
	print("[Player] Currently equipped items: %d" % items.size())
	for item in items:
		print("  - slot=%d level=%d" % [item["slot"], item["level"]])
	
	var should_drop := _should_drop_equipment_on_death()
	print("[Player] _should_drop_equipment_on_death() = %s" % should_drop)
	
	if should_drop:
		_drop_equipped_items(fell_into_pit)
	SaveSystem.save_equipment_drops_only(should_drop and not items.is_empty())
	velocity = Vector2.ZERO
	respawn_countdown.emit(1)

	# ── 死亡特效：变红 + 缩小 + 淡出 ──
	var tween := create_tween()
	for _i in 3:
		tween.tween_property(sprite, "modulate", Color(2.0, 0.2, 0.2, 1.0), 0.08)
		tween.tween_property(sprite, "modulate", Color(1.5, 0.5, 0.5, 1.0), 0.08)
	tween.tween_property(sprite, "scale", Vector2(0.5, 0.5) * sprite.scale, 0.5)
	tween.parallel().tween_property(sprite, "modulate:a", 0.0, 0.5)

	# “死亡完成”后自动回到最近复活点
	tween.tween_callback(respawn)

func _try_oath_fall_rescue() -> bool:
	var scene := get_tree().current_scene
	if scene == null:
		return false
	var rescue := SnowOathManager.try_consume_fall_rescue(
		String(scene.scene_file_path),
		GameManager.current_room_id
	)
	if not bool(rescue.get("success", false)):
		return false
	SaveSystem.save_rope_use(rescue.key)
	global_position = rescue.get("position", _last_safe_position) + Vector2(0, -28)
	_reset_ski_motion()
	velocity = Vector2.ZERO
	var rescued_hp := maxi(1, int(ceil(float(GameManager.player_max_hp) * 0.35)))
	GameManager.player_hp = rescued_hp
	GameManager.hp_changed.emit(rescued_hp, GameManager.player_max_hp)
	_invincible_timer = 1.6
	_respawn_grace = true
	_airborne_peak_y = global_position.y
	_last_grounded_y = global_position.y
	NotificationManager.show_oath("camp_return_rope", "绳结在崖边兜住了我。")
	return true

func _should_drop_equipment_on_death() -> bool:
	if GameManager.developer_mode_enabled:
		return false
	var current_scene: Node = get_tree().current_scene
	if current_scene == null:
		return false
	return current_scene.get("drop_equipment_on_death") == true

func _drop_equipped_items(fell_into_pit: bool) -> void:
	var items := EquipmentManager.get_equipped_items()
	print("[Player] _dro_equipped_items: count=%d" % items.size())
	if items.is_empty():
		return
	var drop_origin := _last_safe_position if fell_into_pit else global_position
	drop_origin.y -= 18.0
	var scene_path := get_tree().current_scene.scene_file_path if get_tree().current_scene else ""
	var parent_node: Node = get_parent()
	for index in items.size():
		var item: Dictionary = items[index]
		var drop_pos := drop_origin + Vector2((index - (items.size() - 1) * 0.5) * 22.0, -4.0 * float(index % 2))
		print("[Player] Dropping slot=%d level=%d at %s" % [item["slot"], item["level"], drop_pos])
		EquipmentManager.unequip(item["slot"])
		var id := GameManager.add_pending_equipment_drop(scene_path, drop_pos, int(item["slot"]), int(item["level"]), String(item["label_text"]))
		print("[Player] Generated drop_id=%s" % id)
		# NOTE: 这里创建的 pickup 会在场景重载时被销毁，实际使用的是 BaseMap 从存档重新生成的
		var pickup: Area2D = _EQUIPMENT_PICKUP_SCENE.instantiate()
		pickup.slot = int(item["slot"])
		pickup.level = int(item["level"])
		pickup.label_text = String(item["label_text"])
		pickup.runtime_drop = true
		pickup.drop_id = id
		pickup.pickup_delay = 0.45
		parent_node.add_child(pickup)
		pickup.global_position = drop_pos

func respawn() -> void:
	wax_remaining = 0.0
	_reset_ski_motion()
	_clear_edge()
	# Restore health for the arriving rider. The outgoing body and its
	# checkpoint stay locked until the next Player enters the scene.
	velocity = Vector2.ZERO
	_cancel_swing()
	max_hp = GameManager.player_max_hp
	hp = max_hp
	GameManager.player_hp = hp
	GameManager.hp_changed.emit(hp, max_hp)
	
	if GameManager.developer_mode_enabled:
		# TrailLab accepts a retry only when world input has been released.
		GameManager.clear_death_retry_state()
		if TrailLab.retry_on_death():
			return

	# 复活逻辑：回到存档点所在地图；如果没有存档点则在当前地图 DefaultSpawn 复活
	var have_save_point: bool = not GameManager.respawn_scene.is_empty() and GameManager.respawn_position != Vector2.ZERO
	var spawn_target: String = SceneManager.SAVE_RESPAWN_POINT if have_save_point else "DefaultSpawn"
	var target_scene: String = GameManager.respawn_scene
	var court := get_tree().current_scene
	if court and court.has_method("can_retry_court") and court.can_retry_court():
		target_scene = court.scene_file_path
		spawn_target = SceneManager.COURT_RETRY + court._active_map_room_id
	if target_scene.is_empty():
		var cs: Node = get_tree().current_scene
		if cs != null:
			target_scene = String(cs.scene_file_path)
	if not target_scene.is_empty():
		if SceneManager.is_transitioning():
			SceneManager.redirect_to(target_scene, spawn_target)
		else:
			SceneManager.go_to(target_scene, spawn_target)
		return

	# A map without a scene path reuses this body in place.
	_is_dead = false
	_respawn_grace = true
	_invincible_timer = 2.0
	GameManager.clear_death_retry_state()
	var pos: Vector2 = GameManager.respawn_position
	if pos == Vector2.ZERO:
		for node in get_tree().get_nodes_in_group("spawn_point"):
			pos = node.global_position
			break
		if pos == Vector2.ZERO:
			pos = Vector2(200, 656)
	global_position = pos
	_airborne_peak_y = global_position.y
	_last_grounded_y = global_position.y
	if sprite:
		sprite.modulate = Color(1, 1, 1, 1)
		sprite.scale = _BASE_SPRITE_SCALE
		sprite.rotation = 0.0
		sprite.position = _visuals.rest
		_visuals.reset()
	apply_floor_snap()
	respawned.emit()

func _update_hit_tint() -> void:
	if _invincible_timer <= 0.0:
		sprite.self_modulate = Color.WHITE
	elif _stagger_timer > 0 and not _respawn_grace:
		sprite.self_modulate = Color(1.0,0.76,0.66)
	else:
		var pulse := 0.5 - 0.5*cos(_invincible_timer*TAU*2.0)
		sprite.self_modulate = Color.WHITE.lerp(Color(0.72,0.92,1.0,0.65), (0.55+0.45*pulse)*smoothstep(0,0.18,_invincible_timer))

# ── Attack hit callback ────────────────────────────────────
func _on_attack_area_body_entered(body: Node) -> void:
	_try_hit_attack_body.call_deferred(body.get_instance_id())

# ── Ice Blade skill ────────────────────────────────────────
func _handle_skill(delta: float) -> void:
	_skill_timer = max(_skill_timer - delta, 0.0)
	if _stagger_timer <= 0.0 and Input.is_action_just_pressed("skill") and _skill_timer <= 0.0 and not _crossing_pass():
		if not GameManager.has_ice_blade:
			return
		_skill_timer = ice_blade_cooldown
		_fire_ice_blade()

func _fire_ice_blade() -> void:
	SoundManager.play_skill_iceblade()
	var blade: Node2D = ICE_BLADE_SCENE.instantiate()
	get_parent().add_child(blade)
	blade.global_position = global_position
	var dir := Vector2(float(_facing), 0.0)
	var blade_damage: int = _get_ice_blade_damage_value()
	# 雪镜二级：额外斜45°第二刀
	blade.init(dir, blade_damage)
	if EquipmentManager.has_equipment(EquipmentManager.Slot.GOGGLES, 2):
		var blade2: Node2D = ICE_BLADE_SCENE.instantiate()
		get_parent().add_child(blade2)
		blade2.global_position = global_position
		blade2.init(Vector2(float(_facing) * 0.707, -0.707), blade_damage)
