extends CharacterBody2D

signal passage_covered
signal attack_performed(world_position: Vector2, snowflow_ratio: float)
signal landed(descent: float)

# ── Stats ──────────────────────────────────────────────────
@export var max_hp: int = 100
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
const _ICE_SURFACE_FRICTION_THRESHOLD: float = 60.0
const _BASE_SPRITE_SCALE := Vector2(0.40, 0.40)
const _BASE_SPRITE_POSITION := Vector2(0.0, -4.0)
const Skis := preload("res://scripts/player/TwinSkis.gd")
var _rider_rest := _BASE_SPRITE_POSITION
const _VISUAL_ROTATION_LERP: float = 0.18
const _VISUAL_SCALE_LERP: float = 0.22
const _VISUAL_OFFSET_LERP: float = 0.20
const _LANDING_SQUASH_DURATION: float = 0.16
const _JUMP_STRETCH_DURATION: float = 0.18
const _ATTACK_POSE_DURATION: float = 0.29
const _SWORD_START := 0.055
const _SWORD_END := 0.185
var _strike_facing := 1
const EDGE_WINDOW := 0.78
var edge_time := 0.0
var edge_speed := 0.0
var _spring_jump := false
const _AIR_KICK_TIME := 0.28
var _air_kick := 0.0
var _edge_planted := false
var _strike_speed := 0.0
var _brake_held := false
var _home_braking := 0.0
var _lab_brake := false
var _brake_started := false
const Impact := preload("res://scripts/systems/BladeImpact.gd")
const Sparks := preload("res://scripts/effects/SteelContact.gd")
var _impact_at := -1.0
var _impact_pause := 0.0
var _impact_lean := 0.0
var _impact_point := Vector2.ZERO
enum BladeDraw { WIDE, CLOSE, HIGH }
var _blade_draw := BladeDraw.WIDE
var _contacted_patrols := {}
@onready var _blade_ribbon := Node2D.new()
var _stride_phase := 0.0
var _settle_time := 0.0
var _brake_load := 0.0
var _landing_load := 0.0
var _rest_phase := 0.0
const _FIELDWORK_DURATION := 0.34
var _fieldwork_remaining := 0.0
var _reach_dir := 1.0
var _passage_shade: ColorRect
const _DEPTH_IN := 0.26
const _DEPTH_OUT := 0.23
var _depth_elapsed := -1.0
var _depth_carriage: Node2D
var _flag_recovery := false
var _depth_target := Vector2.ZERO
var _depth_foot := Vector2.ZERO
var _depth_start_scale := Vector2.ONE
var _depth_start_rotation := 0.0
const _EDGE_SETTLE := preload("res://assets/generated/animation/knight_edge_settle.tres")
const _GENERATED_HEROINE_SHEET_PATH := "res://assets/generated/animation/alpine_rider_motion.webp"
const _GENERATED_HEROINE_BLONDE_SHEET_PATH := "res://assets/generated/animation/alpine_rider_blonde_motion.webp"
const _BLONDE_SKIN_UNLOCK_FLAG := "heroine_blonde_skin_unlocked"
const _BLONDE_SKIN_EQUIPPED_FLAG := "heroine_blonde_skin_equipped"
const _SNOW_SPRAY_MIN_SPEED: float = 120.0
const _SNOWFLOW_TIER_ONE_DAMAGE_MULT: float = 1.15
const _SNOWFLOW_TIER_TWO_DAMAGE_MULT: float = 1.30
const _BASE_MAX_SKI_SPEED: float = EquipmentManager.BASE_SKI_SPEED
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
const _SKI_SPRAY_TEXTURE := preload("res://assets/generated/effects/ski_spray_effect.png")
const _BRAKE_SPRAY_TEXTURE := preload("res://assets/generated/effects/brake_spray_effect.png")
const _LANDING_PUFF_TEXTURE := preload("res://assets/generated/effects/landing_puff_effect.png")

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
var _on_ice_surface: bool = false  # 是否在冰面上（通过 IceSurface Area2D 设置）
var _landing_squash_timer: float = 0.0
var _jump_stretch_timer: float = 0.0
var _attack_visual_timer: float = 0.0
var _snow_spray_timer: float = 0.0
var _current_anim_name: String = ""
var _anim_frame_cursor: int = 0
var _anim_frame_timer: float = 0.0
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _tap_in_buffer := false
var _hurt_control_timer: float = 0.0
var _flinch_timer := 0.0
var _hit_weight := RiderImpact.LIGHT
var _push_dir := 1.0
var _hit_facing := 1
var _stagger_timer := 0.0
var _melee_chain_timer: float = 0.0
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
var anim: AnimationPlayer = null   # 等美术资源就绪后接入

func _ready() -> void:
	add_to_group("player")
	_apply_generated_heroine_sheet()
	sprite.frame_changed.connect(_register_board_contact)
	_blade_ribbon.z_index = 6
	_blade_ribbon.hide()
	add_child(_blade_ribbon)
	_blade_ribbon.draw.connect(_draw_sword_ribbon)
	attack_area.monitoring = false
	# 场景加载时清除死亡重试状态（死亡后场景重载，旧实例的 await 不会继续执行）
	GameManager.clear_death_retry_state()
	GameManager.hp_changed.connect(_on_game_hp_changed)
	# 从 GameManager 同步 HP，确保跨地图 HP 保留
	_on_game_hp_changed(GameManager.player_hp, GameManager.player_max_hp)
	anim = get_node_or_null("AnimationPlayer")
	_configure_generated_animation_player()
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
	print("[Player] _ready OK pos=", global_position)

func _apply_generated_heroine_sheet() -> void:
	if sprite == null:
		return
	var use_blonde := GameManager.has_story_flag(_BLONDE_SKIN_UNLOCK_FLAG) \
		and GameManager.has_story_flag(_BLONDE_SKIN_EQUIPPED_FLAG)
	var texture_path := _GENERATED_HEROINE_BLONDE_SHEET_PATH if use_blonde else _GENERATED_HEROINE_SHEET_PATH
	var texture := load(texture_path) as Texture2D
	if texture == null:
		return
	var held := sprite.frame
	sprite.texture = texture
	sprite.hframes = 12
	sprite.vframes = 5
	sprite.frame = held
	sprite.scale = _BASE_SPRITE_SCALE
	preload("res://scripts/systems/EnemyAnimationTimeline.gd").align_soles(sprite,$CollisionShape2D,Skis.CONTACT_ROW)
	_rider_rest = sprite.position

func refresh_cosmetic_skin() -> void:
	_apply_generated_heroine_sheet()

func _on_story_flag_changed(flag_name: String, _value: bool) -> void:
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
	max_ski_speed = _BASE_MAX_SKI_SPEED + EquipmentManager.max_speed_bonus() + SkillManager.parallel_speed_bonus()
	# 攻击框位置随雪镜距离加成更新（在攻击时动态取）
	_update_attack_hitbox()

func _update_attack_hitbox() -> void:
	if attack_collision == null or attack_collision.shape == null:
		return
	var range_bonus: float = EquipmentManager.attack_range_bonus()
	var forward_reach: float = attack_forward_reach * (1.0 + range_bonus)
	var center_offset: float = forward_reach * 0.5
	var shape: RectangleShape2D = attack_collision.shape as RectangleShape2D
	if shape != null:
		shape.size = Vector2(forward_reach, attack_vertical_size)
	var direction := _strike_facing if _is_attacking else _facing
	attack_area.rotation = _grade()
	attack_area.position = Vector2(center_offset * direction, 0.0).rotated(attack_area.rotation)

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
		edge_speed = minf(absf(velocity.x), max_ski_speed)
		edge_time = edge_window()
		_edge_planted = true
		_settle_time = 0.34

func edge_window() -> float:
	const Marks := preload("res://scripts/systems/HiddenCache.gd")
	var base := EDGE_WINDOW*1.5 if TrailOptions.values.long_edge else EDGE_WINDOW
	return base + (Marks.EDGE_BONUS if Marks.trail_count() >= Marks.EDGE_AT else 0.0)

func _clear_edge() -> void:
	_edge_planted = false
	edge_speed = 0.0
	edge_time = 0.0

func _strike_flow() -> float:
	return maxf(get_snowflow_ratio(), _strike_speed / maxf(max_ski_speed, 1.0))

func _get_attack_damage_value() -> int:
	var speed_bonus: int = int(maxf(absf(velocity.x), _strike_speed) / 50.0)
	var equipment_mult: float = 1.0 + EquipmentManager.attack_damage_bonus()
	var snowflow_mult := _flow_multiplier(_strike_flow())
	var oath_mult := SnowOathManager.get_snowflow_melee_multiplier() if snowflow_mult > 1.0 else 1.0
	return int(round(float(attack_damage + speed_bonus) * equipment_mult * snowflow_mult * oath_mult))

func get_snowflow_ratio() -> float:
	return clampf(absf(velocity.x) / maxf(max_ski_speed, 1.0), 0.0, 1.0)

func get_snowflow_damage_multiplier() -> float:
	return _flow_multiplier(get_snowflow_ratio())

func _flow_multiplier(ratio: float) -> float:
	if ratio >= SnowOathManager.get_snowflow_tier_two_ratio():
		return _SNOWFLOW_TIER_TWO_DAMAGE_MULT
	if ratio >= SnowOathManager.get_snowflow_tier_one_ratio():
		return _SNOWFLOW_TIER_ONE_DAMAGE_MULT
	return 1.0

func _get_ice_blade_damage_value() -> int:
	return int(round(float(ice_blade_damage) * (1.0 + EquipmentManager.attack_damage_bonus())))

func pull_up_at_home() -> void:
	# The victory screen waits 0.45s. Coast to a stop before the edge of town.
	_home_braking = maxf(1400.0, absf(velocity.x) / 0.32)
	_cancel_swing()
	_clear_edge()
	_carving_dash_timer = 0.0

func _physics_process(delta: float) -> void:
	if _is_dead or aboard_balloon:
		return
	if is_traversing_depth():
		_step_depth_passage(delta)
		return
	var was_on_floor: bool = is_on_floor()
	var home := _home_braking > 0.0
	if not home:
		_update_action_buffers(delta, was_on_floor)
	# A strong brake zeroes velocity on the first held tick, before any delayed input edge.
	var braking := home or Input.is_action_pressed("brake")
	_brake_started = braking and not _brake_held
	_brake_held = braking
	_settle_time = maxf(0.0, _settle_time - delta)
	if _brake_started and was_on_floor and absf(velocity.x) > 64.0:
		_brake_load = smoothstep(40.0, max_ski_speed, absf(velocity.x))
		_settle_time = lerpf(0.085, 0.19, _brake_load)
	if not home:
		_update_edge(delta)
	if _brake_started and was_on_floor and absf(velocity.x) > 40.0:
		PlaytestTelemetry.record_brake(absf(velocity.x))
		SoundManager.play_brake_snow()
	# 掉坑死亡线由地图控制；有深层路线的地图会把它放到更低处。
	var pit_death_y := _get_current_pit_death_y()
	if pit_death_y > 0.0 and global_position.y > pit_death_y:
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
	_stride_phase = fmod(_stride_phase+absf(velocity.x)*delta/37.0,TAU)
	_snow_spray_timer = maxf(_snow_spray_timer - delta, 0.0)
	_hurt_control_timer = maxf(_hurt_control_timer - delta, 0.0)
	_flinch_timer = maxf(_flinch_timer - delta, 0.0)
	_stagger_timer = maxf(_stagger_timer - delta, 0.0)
	_melee_chain_timer = maxf(_melee_chain_timer - delta, 0.0)
	if _melee_chain_timer <= 0.0:
		_melee_chain_count = 0
	var _prev_inv := _invincible_timer
	_invincible_timer = max(_invincible_timer - delta, 0.0)
	if _prev_inv > 0.0 and _invincible_timer == 0.0:
		_respawn_grace = false
	if _prev_inv > 0.0:
		_update_hit_tint()
	if _invincible_timer <= 0.0 and $RiderContact.has_overlapping_bodies():
		_check_patrol_contacts()
		if _is_dead: return

	_apply_gravity(delta)
	if home:
		velocity.x = move_toward(velocity.x, 0.0, _home_braking * delta)
	else:
		_handle_movement(delta)
		if _stagger_timer <= 0.0:
			_handle_jump()
			_handle_attack()
		_handle_skill(delta)
	_blade_ribbon.visible = _is_attacking and attack_area.monitoring
	if _blade_ribbon.visible:
		_blade_ribbon.queue_redraw()

	move_and_slide()
	var on_floor_now: bool = is_on_floor()
	_update_fall_damage_state(was_on_floor, on_floor_now)
	if _is_dead:
		return
	if on_floor_now:
		_last_safe_position = global_position
	_handle_body_collision()   # 头盔撞击伤害
	if _is_attacking and attack_area.monitoring:
		_update_attack_hitbox()
	_update_environment_feedback(on_floor_now)
	_update_oath_detection_pulse(delta)
	_update_sprite(delta)

func _update_action_buffers(delta: float, was_on_floor: bool) -> void:
	if was_on_floor:
		_coyote_timer = _COYOTE_TIME
	else:
		_coyote_timer = maxf(_coyote_timer - delta, 0.0)
	if Input.is_action_just_pressed("jump"):
		_jump_buffer_timer = _JUMP_BUFFER_TIME
		_tap_in_buffer = false
	else:
		_jump_buffer_timer = maxf(_jump_buffer_timer - delta, 0.0)
	if _jump_buffer_timer > 0.0 and Input.is_action_just_released("jump"):
		_tap_in_buffer = true
	if Input.is_action_just_pressed("attack"):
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
func _handle_movement(delta: float) -> void:
	var input_dir: float = Input.get_axis("move_left", "move_right")
	if _lab_brake:
		if input_dir or _stagger_timer > 0 or Input.is_action_pressed("jump") or Input.is_action_pressed("attack") \
				or Input.is_action_pressed("skill") or Input.is_action_pressed("brake") or Input.is_action_pressed("interact"):
			_lab_brake = false
		else:
			velocity.x = 0.0
			return

	if _stagger_timer > 0.0:
		# Keep the impulse readable, but never take away the brake near an edge.
		if Input.is_action_pressed("brake"):
			velocity.x = move_toward(velocity.x, 0.0, basic_brake_friction * delta)
		return
	if input_dir != 0:
		_facing = int(sign(input_dir))
	elif is_on_floor() and not _brake_held and _attack_visual_timer <= 0.0 \
			and _hurt_control_timer <= 0.0 and velocity.x * _facing < -walk_speed:
		# A short roll backwards is not a turn. Once the downhill run takes
		# over, the next neutral strike must match the direction on screen.
		_facing = -_facing

	if _try_start_carving_dash(input_dir):
		return
	if _carving_dash_timer > 0.0:
		velocity.x = _carving_dash_dir * max(absf(velocity.x), SkillManager.carving_dash_speed())
		return

	# 动态技能加成
	var friction: float = ski_friction + SkillManager.parallel_friction_bonus()
	var accel: float = ski_accel + SkillManager.carving_accel_bonus()
	if not is_on_floor() or Input.is_action_pressed("brake") or input_dir*get_floor_normal().x >= -0.08:
		_climb_time = 0.0
	var air_ctrl: float = air_friction + SkillManager.carving_air_control_bonus()
	var control_assist: float = _HURT_CONTROL_ASSIST_MULTIPLIER if _hurt_control_timer > 0.0 else 1.0
	var oath_turn_assist := turn_assist_accel * SnowOathManager.get_turn_assist_multiplier()
	oath_turn_assist *= 1.0 + EquipmentManager.refit_bonus(EquipmentManager.Slot.SNOWBOARD) * 0.01

	_on_uphill = false

	if is_on_floor():
		var fn := get_floor_normal()   # 地面法线，ny < 0（指向玩家）
		var slope_x := absf(fn.x)      # 0 = 平地，越大坡越陡
		
		# 优先检查刹车：未解锁技能时提供温和基础刹车，解锁后变成强刹车。
		var can_carving_brake: bool = SkillManager.carving_all_surface_brake() \
			and Input.is_action_pressed("brake") and _is_on_snow_or_ice_surface()
		var can_parallel_brake: bool = SkillManager.parallel_brake_on_snow_only() \
			and Input.is_action_pressed("brake") and _is_on_snow_surface()
		var is_basic_braking: bool = Input.is_action_pressed("brake") \
			and not can_carving_brake and not can_parallel_brake
		
		if can_carving_brake or can_parallel_brake:
			# 强制刹车：瞬间停止并持续保持0速度
			velocity.x = 0.0
			return

		if slope_x > 0.08:   # 在斜坡上
			if is_basic_braking:
				velocity.x = move_toward(
					velocity.x,
					0.0,
					(friction + basic_brake_friction * 0.72) * control_assist * delta
				)
				if absf(velocity.x) < 8.0:
					velocity.x = 0.0
				return
			# 下坡切线：旋转 fn 使 Y > 0（指向屏幕下方 = 下坡）
			var tangent := Vector2(-fn.y, fn.x)
			if tangent.y < 0:
				tangent = -tangent
			var downhill_dir: float = sign(tangent.x)   # +1=向右下坡，-1=向左下坡

			var is_uphill: bool = (input_dir != 0) and (sign(input_dir) != downhill_dir)

			if is_uphill:
				_on_uphill = true
				# A sustained push helps long climbs, without speeding up fine adjustments.
				_climb_time += delta
				var gain := smoothstep(0.14,0.72,_climb_time)
				var grip := 1.24 if GameManager.has_story_flag("cirque_cloud_spurs") else 1.0
				var uphill_max: float = walk_speed * absf(fn.y) * lerpf(0.72,1.08*grip,gain)
				var uphill_accel := (accel * (0.72+0.32*gain) + oath_turn_assist * 0.45) * control_assist
				velocity.x = move_toward(velocity.x, input_dir * uphill_max, uphill_accel * delta)
			else:
				# 下坡或松手：g * sin(angle) = g * slope_x，持续加速
				velocity.x += downhill_dir * gravity * slope_x \
					* SnowOathManager.get_downhill_accel_multiplier() * delta
				if input_dir != 0:
					velocity.x += input_dir * accel * 0.25 * control_assist * delta
				velocity.x = clamp(velocity.x, -max_ski_speed, max_ski_speed)
		else:
			# 平地：动量模型
			if get_snowflow_ratio() >= SnowOathManager.get_snowflow_tier_one_ratio():
				friction *= SnowOathManager.get_tier_one_friction_multiplier()
			if is_basic_braking:
				velocity.x = move_toward(velocity.x, 0.0, (friction + basic_brake_friction) * control_assist * delta)
			elif input_dir != 0:
				var steering_accel := accel
				if velocity.x * input_dir < -20.0:
					steering_accel += oath_turn_assist
				velocity.x = move_toward(
					velocity.x,
					input_dir * max_ski_speed,
					steering_accel * control_assist * delta
				)
			else:
				velocity.x = move_toward(velocity.x, 0.0, friction * delta)
				if absf(velocity.x) < 6.0:
					velocity.x = 0.0
			velocity.x = clamp(velocity.x, -max_ski_speed, max_ski_speed)
	else:
		if input_dir != 0:
			# Leaning forward sets a minimum steering speed; it must not
			# multiply the speed carried off the lip again on every tick.
			var carried := minf(absf(velocity.x), max_ski_speed)
			var air_target_speed := maxf(walk_speed * absf(input_dir), carried)
			var air_steering := air_ctrl * EquipmentManager.steering_multiplier()
			if velocity.x * input_dir < -20.0:
				air_steering += oath_turn_assist * 0.48
			velocity.x = move_toward(
				velocity.x,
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
				SoundManager.play_landing_snow(_landing_load)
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

func _place_in_passage(at: Vector2) -> void:
	_home_braking = 0.0
	_lab_brake = false
	_cancel_swing()
	_clear_edge()
	_spring_jump = false
	_air_kick = 0.0
	_skis.set_down = false
	_jump_buffer_timer = 0.0
	_coyote_timer = 0.0
	_carving_dash_timer = 0.0
	_stagger_timer = 0.0
	_flinch_timer = 0.0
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
	global_position = at
	sprite.flip_h = returning
	sprite.frame = POSES[roundi(seated * (POSES.size()-1))]
	sprite.position = _rider_rest
	sprite.rotation = sway
	sprite.scale = _BASE_SPRITE_SCALE
	_skis.visible = seated < 0.32
	_skis.pitch = 0.0

func is_traversing_depth() -> bool:
	return _depth_elapsed >= 0.0

func enter_depth_passage(mouth: Vector2, destination: Vector2, carriage: Node2D = null) -> bool:
	if is_traversing_depth() or _is_dead or not is_on_floor():
		return false
	_begin_passage(mouth, destination, false)
	if carriage:
		_depth_carriage = carriage
		carriage.board(self, mouth, destination)
	return true

func return_to_flag(destination: Vector2) -> void:
	if is_traversing_depth() or _is_dead: return
	_begin_passage(global_position + Vector2.DOWN * 98, destination, true)

func _begin_passage(mouth: Vector2, destination: Vector2, recovery: bool) -> void:
	_flag_recovery = recovery
	_cancel_swing()
	_fieldwork_remaining = 0.0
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
	_current_anim_name = ""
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
	if is_instance_valid(_depth_carriage):
		_depth_carriage.release(_depth_elapsed >= _DEPTH_IN + _DEPTH_OUT)
		_depth_carriage = null
	if is_instance_valid(_passage_shade): _passage_shade.hide()
	_depth_elapsed = -1.0
	_flag_recovery = false
	sprite.modulate.a = 1.0
	sprite.scale = _BASE_SPRITE_SCALE
	sprite.rotation = 0.0
	sprite.position = _rider_rest
	_coyote_timer = 0.0
	_current_anim_name = ""

func reach_for_keepsake(at: Vector2) -> void:
	if _is_dead or not is_on_floor() or is_traversing_depth() or _is_attacking or _flinch_timer>0.0:
		return
	_reach_dir = signf(at.x-global_position.x)
	if is_zero_approx(_reach_dir): _reach_dir = _facing
	_fieldwork_remaining = _FIELDWORK_DURATION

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

func _is_on_snow_surface() -> bool:
	return is_on_floor() and not _on_ice_surface

func _is_on_snow_or_ice_surface() -> bool:
	return is_on_floor()

func set_on_ice_surface(on_ice: bool) -> void:
	_on_ice_surface = on_ice

# ── Helmet collision damage (头盔撞击) ─────────────────────
# 玩家不与敌人体发生物理碰撞，因此这里用前向近距离检测来结算冲撞伤害
var _collision_hit_set: Dictionary = {}

const CONTACT_RULES := preload("res://scripts/systems/EnemyCombatRules.gd")
const PATROL_IMPACT := 20
const FULL_SPEED_IMPACT_BONUS := 8

# Evaluate contact on the same physics snapshot as the overlap. The rider can
# share a volume before reaching the same shelf or before an enemy reappears.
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
		var speed := smoothstep(walk_speed, max_ski_speed, absf(velocity.x))
		var damage := PATROL_IMPACT + 2 * GameManager.evolution_count + roundi(FULL_SPEED_IMPACT_BONUS * speed)
		take_damage(damage, body.global_position, "巡兵碰撞", RiderImpact.GRAZE)
		return

func _handle_body_collision() -> void:
	if not EquipmentManager.has_equipment(EquipmentManager.Slot.HELMET):
		_collision_hit_set.clear()
		return
	var spd := absf(velocity.x)
	if spd < collision_speed_threshold:
		_collision_hit_set.clear()
		return
	var move_dir := signf(velocity.x)
	if is_zero_approx(move_dir):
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
		# Body callbacks arrive after movement. Let the active forward swing
		# own this pass; a helmet hit now would erase the enemy's charge first.
		if _strike_facing == move_dir and ((_is_attacking and attack_area.monitoring) \
				or (_attack_visual_timer > 0.0 and _attack_hit_bodies.has(enemy))):
			continue
		var dmg := int(float(attack_damage) * EquipmentManager.collision_damage_mult())
		var hit := Impact.new()
		if hit.land(enemy, global_position, Vector2(move_dir, 0), dmg):
			_collision_hit_set[enemy] = true
			hit.heavy = true
			Sparks.new().play(get_parent(), hit)

# ── Jump ───────────────────────────────────────────────────

var _double_jump_used: bool = false

func _can_spring() -> bool:
	# The first brake press still belongs to Carving; let the edge bite first.
	return _edge_planted and is_on_floor() and _settle_time <= 0.26 and absf(velocity.x) <= 45.0 \
		and _attack_buffer_timer <= 0.0 and not _is_attacking

func _spring_from_edge() -> bool:
	if not _can_spring() or not Input.is_action_just_pressed("jump"):
		return false
	var steer := Input.get_axis("move_left","move_right")
	if absf(steer) < 0.5: return false
	velocity.x = signf(steer) * minf(edge_speed, max_ski_speed) * 0.76
	_clear_edge()
	_settle_time = 0.0
	_spawn_snow_spray(0.55)
	return true

func _handle_jump() -> void:
	var cut := Input.is_action_just_released("jump")
	if is_on_floor():
		_double_jump_used = false
	if _jump_buffer_timer > 0.0:
		if is_on_floor() or _coyote_timer > 0.0:
			_spring_jump = _spring_from_edge()
			velocity.y = jump_force
			_jump_buffer_timer = 0.0
			_coyote_timer = 0.0
			_double_jump_used = false
			_jump_stretch_timer = _JUMP_STRETCH_DURATION
		elif SkillManager.can_double_jump() and not _double_jump_used:
			_spring_jump = false
			velocity.y = jump_force * 0.85   # 二段跳略低于第一跳
			_jump_buffer_timer = 0.0
			_double_jump_used = true
			if not _is_attacking and _attack_visual_timer <= 0.0 and _flinch_timer <= 0.0:
				_air_kick = _AIR_KICK_TIME
			_jump_stretch_timer = _JUMP_STRETCH_DURATION * 0.9
		# A tap released before landing and its release edge must only cut once.
		if _jump_buffer_timer == 0.0:
			cut = cut or _tap_in_buffer
	if cut and velocity.y < -140.0:
		velocity.y *= _JUMP_RELEASE_MULTIPLIER

# ── Attack ─────────────────────────────────────────────────
func _handle_attack() -> void:
	if _attack_buffer_timer > 0.0 and _attack_timer <= 0.0:
		_attack_buffer_timer = 0.0
		_attack_timer = attack_cooldown
		_is_attacking = true
		_attack_visual_timer = _ATTACK_POSE_DURATION
		_strike_speed = edge_speed
		_clear_edge()
		attack_performed.emit(global_position, _strike_flow())
		_attack_hit_bodies.clear()
		_returned_ice = false
		_impact_at = -1.0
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


const TIP_PIXELS := [Vector2(121,14),Vector2(198,36),Vector2(226,99),Vector2(207,156)]

func _draw_sword_ribbon() -> void:
	# Follow the painted tips of frames 11-14 instead of an independent emitter.
	var age := _swing_drawing_time()
	var t := clampf(inverse_lerp(_SWORD_START,_SWORD_END,age),0,1)
	var weight := sin(PI*t)
	if weight < 0.02: return
	var index := sprite.frame-11
	var halfway := sprite.frame in [57,58,59]
	if halfway: index = sprite.frame-57
	if index < 0 or index > 3: return
	var hub := Vector2(128,100)
	var tip: Vector2 = TIP_PIXELS[index]-hub
	if halfway:
		tip = tip.slerp(TIP_PIXELS[index+1]-hub,0.5)
	var hub_local := sprite.get_rect().position+hub
	var line := PackedVector2Array()
	var lights := PackedColorArray()
	var inside := PackedVector2Array()
	for i in 19:
		var u := i/18.0
		var ray := tip.rotated(-(1.0-u)*minf(t*4.6,1.32))
		ray.x *= _strike_facing
		var edge := hub_local+ray
		line.append(sprite.transform*edge)
		lights.append(Color(1.0,0.83,0.49,weight*u) if _strike_speed > 0 else Color(0.83,0.97,1.0,weight*u))
		inside.append(sprite.transform*(edge-ray.normalized()*(0.3+14.0*sin(PI*u)*weight)))
	inside.reverse()
	var tint := lights.duplicate()
	for pt in inside: tint.append(Color(0.20,0.72,0.98,0))
	_blade_ribbon.draw_polygon(line+inside,tint)
	_blade_ribbon.draw_polyline_colors(line,lights,1.8,true)
	if _impact_at >= 0.0:
		_contact_fan(line[-1])


# Let the last sliver of snow travel from the painted blade to the actual
# impact, even for long-reach goggles. Never draw toward a prospective target.
func _contact_fan(tip: Vector2) -> void:
	var elapsed := _ATTACK_POSE_DURATION - _attack_visual_timer - _impact_at
	var flash := 1.0 - smoothstep(0.015, 0.065, elapsed)
	var strike := to_local(_impact_point)
	var span := strike - tip
	if flash <= 0.0 or span.x * _strike_facing <= 2.0 or span.length() > 82.0:
		return
	var normal := span.orthogonal().normalized() * _strike_facing
	var width := minf(6.0, 0.16 * span.length()) * flash
	var belly := tip.lerp(strike, 0.44)
	_blade_ribbon.draw_colored_polygon(PackedVector2Array([
		tip, belly + normal * width, strike, belly - normal * width * 0.22,
	]), Color(0.91, 0.98, 1.0, flash * 0.81))

func _cancel_swing() -> void:
	_strike_speed = 0.0
	_is_attacking = false
	_attack_buffer_timer = 0.0
	_attack_visual_timer = 0.0
	_impact_at = -1.0
	_attack_hit_bodies.clear()
	attack_area.set_deferred("monitoring", false)
	_blade_ribbon.hide()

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
	meet_steel(ball.global_position, ball.direction)


func meet_steel(point: Vector2, outgoing := Vector2.ZERO) -> void:
	var hit := Impact.new()
	hit.kind = Impact.Kind.ANSWER
	hit.direction = outgoing if outgoing != Vector2.ZERO else Vector2(_strike_facing, 0).rotated(attack_area.global_rotation)
	hit.heavy = true
	hit.point = point
	_meet_blade(hit)
	Sparks.new().play(get_parent(), hit)


func _try_hit_attack_body(id: int) -> void:
	var body := instance_from_id(id) as Node2D
	if not _is_attacking or not attack_area.monitoring or body == null:
		return
	if _attack_hit_bodies.has(body) or not CONTACT_RULES.share_lane(self, body):
		return
	var hit := Impact.new()
	var axis := Vector2(_strike_facing, 0).rotated(attack_area.global_rotation)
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
	if _apply_melee_chain_posture(body, hit.damage):
		hit.kind = Impact.Kind.BREAK
	_meet_blade(hit)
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
	if sprite:
		var facing_left := _get_visual_facing() == -1
		if sprite.flip_h != facing_left:
			sprite.flip_h = facing_left
			_skis.refresh()
	var visual_input := Input.get_axis("move_left", "move_right")
	var is_turning_against_momentum := absf(velocity.x) > 64.0 and not is_zero_approx(visual_input) \
			and signf(visual_input) != signf(velocity.x)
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
		if _air_kick > 0.0:
			_play_anim("jump_again",delta)
		elif _skimming_lip(global_position.y - _airborne_peak_y):
			_play_anim(_current_anim_name, delta)
		elif velocity.y >= 70:
			_play_anim("fall",delta)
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
	elif _fieldwork_remaining > 0.0 and absf(velocity.x)<48:
		_play_anim("gather", delta)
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
		_play_anim("unbrace", delta)
	elif _current_anim_name in ["land", "land_fast", "glide", "run", "ski", "attack"]:
		_play_anim("rise", delta)
	elif _current_anim_name in ["rise", "unbrace"] and anim and anim.is_playing():
		_play_anim(_current_anim_name, delta)
	else:
		_play_anim("idle", delta)
	_rest_phase = fmod(_rest_phase + delta * 2.8, TAU) if _current_anim_name == "idle" else 0.0
	if not is_on_floor():
		_skis.approach_landing(self,delta)
	var edge := -0.075 if _current_anim_name == "brake" else (lerpf(0.06,0.01,smoothstep(-300,360,velocity.y)) if not is_on_floor() else 0.0)
	var tuck := sin(PI * _air_kick / _AIR_KICK_TIME)
	_skis.bank = lerpf(_skis.bank,edge + 0.21*tuck,1.0-exp(-(15.0+6.0*tuck)*delta))
	_update_sprite_motion_pose(tuck)

const _ANIM_SEQUENCES := {
	"jump_edge":[5,52,3,49,4,42,6],
	"jump_idle":[50,4,42,6], "jump_fast":[49,4,42,6], "jump_again":[6,43,7,44,3,37,22,37,3,44,7,43,6],
	"land_fast":[7,51,5,52,3,53,20],
	"idle":[0], "glide":[1,31,2,32,20,33,23,34], "ski":[20,35,21,36,22,37,3,38,22,39,23,40],
	"run":[1,25,16,26,17,27,18,28,19,29,2,30],
	"unbrace":[5,54,1,24,0], "rise":[2,31,1,24,0],
	"brake":[2,41,5], "jump":[48,4,42,6], "fall":[6,43,7], "land":[7,51,5,52,3,45,2], "gather":[0,24,1,54,5,55,7,51,5,54,1,24,0],
	"attack":[8,9,10,56,11,57,12,58,13,59,14,46,15,47], "hurt":[5], "dead":[7],
}
const _SWING_KEYS := [0.0,0.015,0.032,0.048,_SWORD_START,0.08,0.096,0.112,0.129,0.145,0.161,_SWORD_END,_SWORD_END+0.019,0.25]
const _ANIM_FRAME_SECONDS := {
	"jump_edge":0.033, "jump_idle":0.038,"jump_fast":0.038,"jump_again":_AIR_KICK_TIME/13.0,"land_fast":0.021,
	"rise":0.026,"unbrace":0.035,
	"idle":0.36,"glide":0.08,"ski":0.0525,"run":0.0475,"brake":0.04,"jump":0.038,
	"fall":0.07,"land":0.021,"gather":0.027,"hurt":0.18,"dead":0.18,
}
const _LOOPING_ANIMATIONS: Array[String] = ["idle","glide","ski","run"]

func _configure_generated_animation_player() -> void:
	if anim == null:
		return
	# Apply the frame before planting the two bindings, including at low render FPS.
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if anim.has_animation_library(""):
		anim.remove_animation_library("")
	var library := AnimationLibrary.new()
	for animation_name_value in _ANIM_SEQUENCES.keys():
		var animation_name := String(animation_name_value)
		var sequence: Array = _ANIM_SEQUENCES[animation_name]
		var frame_seconds := float(_ANIM_FRAME_SECONDS.get(animation_name, 0.12))
		var generated_animation := Animation.new()
		generated_animation.length = maxf(frame_seconds * float(sequence.size()), 0.05)
		if animation_name == "attack":
			generated_animation.length = _ATTACK_POSE_DURATION
		generated_animation.loop_mode = Animation.LOOP_LINEAR if animation_name in _LOOPING_ANIMATIONS else Animation.LOOP_NONE
		var track_index := generated_animation.add_track(Animation.TYPE_VALUE)
		generated_animation.track_set_path(track_index, NodePath("Sprite2D:frame"))
		generated_animation.value_track_set_update_mode(track_index, Animation.UPDATE_DISCRETE)
		for frame_index in range(sequence.size()):
			generated_animation.track_insert_key(
				track_index,
				_SWING_KEYS[frame_index] if animation_name == "attack" else float(frame_index) * frame_seconds,
				int(sequence[frame_index])
			)
		library.add_animation(animation_name, generated_animation)
	anim.add_animation_library("", library)

func _play_anim(anim_name: String, delta: float = 0.0) -> void:
	if anim_name == "attack":
		# The sword and its hitbox share physics time, even when a hit briefly holds the pose.
		var age := _swing_drawing_time()
		if anim and _current_anim_name != anim_name:
			anim.play(anim_name)
			anim.pause()
		_current_anim_name = anim_name
		if anim:
			anim.seek(age,true)
		else:
			var index := clampi(_SWING_KEYS.bsearch(age,false)-1,0,_SWING_KEYS.size()-1)
			sprite.frame = _ANIM_SEQUENCES.attack[index]
		return
	if not anim:
		_play_generated_frame_sequence(anim_name, delta)
		return
	if not anim.has_animation(anim_name):
		return
	if anim_name == "ski" or anim_name == "run":
		anim.speed_scale = lerpf(0.78, 1.45, clampf(absf(velocity.x) / maxf(max_ski_speed, 1.0), 0.0, 1.0))
	else:
		anim.speed_scale = 1.0
	if _current_anim_name != anim_name:
		var sync_stride := _current_anim_name in ["glide","run","ski"] and anim_name in ["glide","run","ski"] and anim.is_playing()
		var stride_phase := anim.current_animation_position / maxf(anim.current_animation_length,0.001) if sync_stride else 0.0
		_current_anim_name = anim_name
		anim.play(anim_name)
		if sync_stride:
			anim.seek(stride_phase * anim.get_animation(anim_name).length,true)
		else:
			anim.advance(0.0)
	elif anim.is_playing():
		anim.advance(delta)

func _play_generated_frame_sequence(anim_name: String, delta: float) -> void:
	if sprite == null:
		return
	if not _ANIM_SEQUENCES.has(anim_name):
		return
	var sequence: Array = _ANIM_SEQUENCES[anim_name]
	if sequence.is_empty():
		return
	if _current_anim_name != anim_name:
		_current_anim_name = anim_name
		_anim_frame_cursor = 0
		_anim_frame_timer = 0.0
		sprite.frame = int(sequence[_anim_frame_cursor])
		return
	_anim_frame_timer += delta
	var frame_seconds: float = float(_ANIM_FRAME_SECONDS.get(anim_name, 0.12))
	while _anim_frame_timer >= frame_seconds and sequence.size() > 1:
		_anim_frame_timer -= frame_seconds
		_anim_frame_cursor = (_anim_frame_cursor + 1) % sequence.size() if anim_name in _LOOPING_ANIMATIONS else mini(_anim_frame_cursor + 1,sequence.size()-1)
		sprite.frame = int(sequence[_anim_frame_cursor])

func _get_visual_facing() -> int:
	if _stagger_timer > 0.0:
		return _hit_facing
	if _attack_visual_timer>0:
		return _strike_facing
	return _facing

func _update_sprite_motion_pose(tuck: float) -> void:
	if sprite == null or _is_dead:
		return
	var target_rotation: float = 0.0
	var target_scale: Vector2 = _BASE_SPRITE_SCALE
	var target_position := _rider_rest
	var speed_ratio: float = clampf(absf(velocity.x) / maxf(max_ski_speed, 1.0), 0.0, 1.0)
	var travel_dir: float = signf(velocity.x)
	if is_zero_approx(travel_dir):
		travel_dir = float(_get_visual_facing())

	if is_on_floor():
		target_rotation += travel_dir * speed_ratio * 0.045
		target_scale.y *= 1.0 - speed_ratio*(0.014+0.013*cos(_stride_phase))
		target_rotation += clampf(_skis.bank_angle*0.52,-0.32,0.32)
		if _current_anim_name == "brake":
			var bite := maxf(speed_ratio, _brake_load * smoothstep(0.0, 0.10, _settle_time))
			target_rotation -= travel_dir * (0.04 + 0.07 * bite)
			target_scale.x *= 1.02 + 0.035 * bite
			target_scale.y *= 0.975 - 0.055 * bite
			target_position.x -= travel_dir * bite * 3.6
		elif _current_anim_name == "idle":
			target_scale.y *= 1.0 + 0.012 * sin(_rest_phase)
			target_rotation += travel_dir * 0.008 * sin(_rest_phase * 2.0)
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

	if _attack_visual_timer > 0.0:
		var attack_weight := _EDGE_SETTLE.sample(1.0-_attack_visual_timer / _ATTACK_POSE_DURATION)
		var phase := _swing_drawing_time() / _ATTACK_POSE_DURATION
		var lean := -0.068*(1.0-smoothstep(0.06,0.28,phase)) + 0.14*sin(PI*smoothstep(0.15,0.94,phase))
		if _impact_at >= 0.0:
			var elapsed := _ATTACK_POSE_DURATION - _attack_visual_timer - _impact_at
			var pressure := 1.0 - smoothstep(_impact_pause, _impact_pause + 0.072, elapsed)
			lean += _impact_lean * pressure
			target_scale.y *= 1.0 - 0.039 * pressure
		target_rotation += _strike_facing * lean
		target_position.x += _strike_facing * (38.0*lean+2.0*attack_weight)
		target_scale.x *= 1.0 + 0.025 * attack_weight

	if _flinch_timer > 0.0:
		var progress := 1.0 - _flinch_timer / float(RiderImpact.RECOIL[_hit_weight])
		var recoil: float = (1.0-smoothstep(0.08,1.0,progress)) * [0.045,0.12,0.22][_hit_weight]
		target_rotation -= _push_dir * recoil
		target_position.x += _push_dir * recoil * 18.0
		target_scale.y *= 1.0 - recoil * 0.39
	if _current_anim_name == "gather":
		var weight := sin(PI*clampf(_fieldwork_remaining/_FIELDWORK_DURATION,0.0,1.0))
		target_rotation += _reach_dir*weight*0.12
		target_position.x += _reach_dir*weight*4.0
		target_scale.y *= 1.0-0.12*weight

	sprite.rotation = lerp_angle(sprite.rotation, target_rotation, _VISUAL_ROTATION_LERP)
	sprite.scale = sprite.scale.lerp(target_scale, _VISUAL_SCALE_LERP)
	sprite.position = sprite.position.lerp(target_position, _VISUAL_OFFSET_LERP)
	_register_board_contact()

func _register_board_contact() -> void:
	if not _is_dead and is_on_floor() and not is_traversing_depth():
		_skis.pitch = _skis.pitch_on(_skis.bank_angle)
		var boot := _skis.contact()
		sprite.position.y = _skis.foot_y + (sprite.position.x+boot.x)*tan(_skis.bank_angle) - boot.y

func _update_environment_feedback(on_floor_now: bool) -> void:
	var speed_ratio := clampf(absf(velocity.x) / maxf(max_ski_speed, 1.0), 0.0, 1.0)
	var is_braking := _brake_held and absf(velocity.x) > 16.0
	SoundManager.update_player_motion(speed_ratio, is_braking, on_floor_now)
	if not on_floor_now or _snow_spray_timer > 0.0:
		return
	var speed := absf(velocity.x)
	if speed < _SNOW_SPRAY_MIN_SPEED and not is_braking:
		return
	var strength := clampf(speed / maxf(max_ski_speed, 1.0), 0.16, 1.0)
	if _on_uphill and not is_braking:
		strength *= 0.46
	if is_braking:
		strength = minf(strength + 0.28, 1.25)
	_spawn_snow_spray(strength, false)
	_snow_spray_timer = lerpf(0.13, 0.045, clampf(strength, 0.0, 1.0))

func _spawn_snow_spray(strength: float, burst: bool = false) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var speed := absf(velocity.x)
	var travel_dir := signf(velocity.x)
	if is_zero_approx(travel_dir):
		travel_dir = float(_facing)
	var spray_dir := -travel_dir
	_spawn_generated_snow_effect(strength, burst, spray_dir)
	var count := roundi(lerpf(1.0, 9.0 if burst else 5.0, clampf(strength, 0.0, 1.0)))
	var grade := _grade()
	var base_color := Color(0.78, 0.95, 1.0, 0.76) if _on_ice_surface else Color(0.92, 0.98, 1.0, 0.82)
	for _index in range(count):
		var fleck := Line2D.new()
		fleck.name = "PlayerSnowFleck"
		fleck.width = randf_range(1.0, 2.4)
		fleck.default_color = base_color
		fleck.z_index = -1
		fleck.rotation = grade
		var local_end := Vector2(
			spray_dir * randf_range(10.0, 34.0 + speed * 0.025),
			randf_range(-18.0, 7.0)
		)
		fleck.points = PackedVector2Array([Vector2.ZERO, local_end])
		parent.add_child(fleck)
		fleck.global_position = global_position + Vector2(0, 21) + Vector2(
			spray_dir * randf_range(14.0, 26.0), randf_range(-2.0, 2.0)).rotated(grade)
		var tween := create_tween()
		tween.tween_property(fleck, "position", fleck.position + Vector2(spray_dir * randf_range(10.0, 28.0), randf_range(-10.0, 5.0)), 0.22)
		tween.parallel().tween_property(fleck, "modulate:a", 0.0, 0.22)
		tween.tween_callback(fleck.queue_free)

func _spawn_generated_snow_effect(strength: float, burst: bool, spray_dir: float) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var visual := Sprite2D.new()
	visual.name = "GeneratedSnowInteraction"
	var is_braking := _brake_held and absf(velocity.x) > 16.0
	visual.texture = _LANDING_PUFF_TEXTURE if burst else (_BRAKE_SPRAY_TEXTURE if is_braking else _SKI_SPRAY_TEXTURE)
	visual.flip_h = spray_dir > 0.0
	visual.z_index = -1
	visual.rotation = _grade()
	var base_scale := lerpf(0.11, 0.35, clampf(strength, 0.0, 1.0))
	var size := visual.texture.get_size()
	if burst:
		# The source is a ring seen from above. Project its near lip onto the slope.
		visual.region_enabled = true
		visual.region_rect = Rect2(0, size.y * 0.52, size.x, size.y * 0.48)
		visual.offset.y = -size.y * 0.18
		visual.scale = Vector2(1.2, 0.58) * base_scale
	else:
		visual.offset = Vector2(spray_dir * size.x * 0.34, -size.y * (0.39 if is_braking else 0.27))
		visual.scale = Vector2(1.0, 0.79 if is_braking else 0.60) * base_scale
	visual.modulate = Color(0.82, 0.96, 1.0, 0.72) if _on_ice_surface else Color(1.0, 1.0, 1.0, 0.82)
	parent.add_child(visual)
	visual.modulate.a *= clampf(strength * 0.9 + 0.22, 0.30, 1.0)
	visual.global_position = global_position + Vector2(0, 21) + Vector2(0 if burst else spray_dir * 20.0, 0).rotated(_grade())
	var tween := visual.create_tween().set_parallel(true)
	tween.tween_property(visual, "scale", visual.scale * 1.18, 0.28)
	tween.tween_property(visual, "modulate:a", 0.0, 0.28)
	tween.chain().tween_callback(visual.queue_free)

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
func _meet_blade(hit: Impact) -> void:
	if _impact_at >= 0.0:
		return
	_impact_at = _ATTACK_POSE_DURATION - _attack_visual_timer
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
func take_damage(amount: int, hit_source_position: Vector2 = Vector2.ZERO, source_name: String = "", weight: int = RiderImpact.LIGHT) -> void:
	if GameManager.developer_mode_enabled and GameManager.developer_invulnerable: return
	if _invincible_timer > 0.0 or _is_dead or is_traversing_depth() or aboard_balloon:
		return
	var final_damage: int = _get_incoming_damage_value(amount, source_name)
	_last_damage_source = source_name if not source_name.strip_edges().is_empty() else "未知伤害"
	GameManager.take_damage(final_damage)
	hp = GameManager.player_hp
	_hit_facing = _get_visual_facing()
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
	_log_damage_source(final_damage, hit_source_position, source_name)
	PlaytestTelemetry.record_hit(_last_damage_source, final_damage)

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
	if _is_dead or is_traversing_depth() or aboard_balloon or amount <= 0:
		return
	_last_damage_source = "寒冷区域"
	GameManager.take_damage(amount)
	hp = GameManager.player_hp
	_log_damage_source(amount, Vector2.ZERO, _last_damage_source)
	PlaytestTelemetry.record_hit(_last_damage_source, amount)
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
	_is_dead = true
	sprite.self_modulate = Color.WHITE
	_cancel_swing()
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
	SaveSystem.save_equipment_drops_only()  # 只保存掉落物品，不覆盖复活点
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
	await tween.finished
	GameManager.clear_death_retry_state()
	respawn()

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
	global_position = rescue.get("position", _last_safe_position) + Vector2(0, -28)
	velocity = Vector2.ZERO
	var rescued_hp := maxi(1, int(ceil(float(GameManager.player_max_hp) * 0.35)))
	GameManager.player_hp = rescued_hp
	GameManager.hp_changed.emit(rescued_hp, GameManager.player_max_hp)
	_invincible_timer = 1.6
	_respawn_grace = true
	_airborne_peak_y = global_position.y
	_last_grounded_y = global_position.y
	NotificationManager.show_item_acquired("回营绳", "绳结把你拉回本房入口，保留35%生命。")
	return true

func _should_drop_equipment_on_death() -> bool:
	if GameManager.developer_mode_enabled:
		return false
	var current_scene: Node = get_tree().current_scene
	if current_scene == null:
		return false
	return bool(current_scene.get("drop_equipment_on_death"))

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
	_clear_edge()
	print("[Player] respawn() called")
	GameManager.clear_death_retry_state()
	velocity = Vector2.ZERO
	_cancel_swing()
	_collision_hit_set.clear()
	_is_dead = false
	_respawn_grace = true
	_invincible_timer = 2.0
	max_hp = GameManager.player_max_hp
	hp = max_hp
	GameManager.player_hp = hp
	GameManager.hp_changed.emit(hp, max_hp)
	
	if GameManager.developer_mode_enabled and TrailLab.retry_on_death(): return
	print("[Player] Equipment after respawn:")
	var items := EquipmentManager.get_equipped_items()
	print("[Player] Equipped items: %d" % items.size())
	for item in items:
		print("  - slot=%d level=%d" % [item["slot"], item["level"]])

	# 复活逻辑：回到存档点所在地图；如果没有存档点则在当前地图 DefaultSpawn 复活
	var have_save_point: bool = not GameManager.respawn_scene.is_empty() and GameManager.respawn_position != Vector2.ZERO
	var spawn_target: String = SceneManager.SAVE_RESPAWN_POINT if have_save_point else "DefaultSpawn"
	var target_scene: String = GameManager.respawn_scene
	var court := get_tree().current_scene
	if court and court.has_method("can_retry_court") and court.can_retry_court():
		target_scene = court.scene_file_path
		spawn_target = SceneManager.COURT_RETRY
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
		sprite.position = _rider_rest
		_current_anim_name = ""
		_anim_frame_cursor = 0
		_anim_frame_timer = 0.0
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
	if _stagger_timer <= 0.0 and Input.is_action_just_pressed("skill") and _skill_timer <= 0.0:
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
