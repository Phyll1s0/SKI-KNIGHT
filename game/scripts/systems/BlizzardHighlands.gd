extends "res://scripts/systems/BaseMap.gd"
# The valley is sheltered; the exposed traverse trades warmth for speed.

const _MAP_VISUAL_HELPER := preload("res://scripts/systems/MapVisualHelper.gd")
const _HIGHLANDS_PAINTERLY_BACKDROP := "res://assets/generated/backgrounds/blizzard_highlands_painterly_backdrop.png"
const _BLIZZARD_SURFACE_TEXTURE := "res://assets/generated/terrain/blizzard_hardpack_surface.png"
const _BLIZZARD_FOREGROUND_TEXTURE := "res://assets/generated/foregrounds/blizzard_flag_foreground.png"
const _BOSS2_DEFEATED_FLAG := "boss2_defeated"
const _BOSS2_INTRO_SEEN_FLAG := "boss2_intro_seen"
const _BOSS2_INTRO_QUOTE := "盾内侧的铭牌写着：风门卫长，赫尔岑。\n他背向王座、面朝来路；守的从来是不该被风吹开的第二扇门。"
const _BOSS2_DEFEAT_QUOTE := "赫尔岑终于把盾放平了。盾后不是王座，是一条下井的梯子。\n「她来过。她没往上走，她去找风是从哪里漏出来的。」"
const _BOSS2_IDENTITY_ENTRY_ID := "boss_identity_second_lock"
const _BOSS2_ARENA_LAYOUT_NAME := "GeneratedBoss2ArenaLayout"
const _BOSS2_ARENA_GATE_NAME := "Boss2ArenaGate"
const _BOSS2_ARENA_TRIGGER_NAME := "Boss2ArenaTrigger"
const _WIND_CYCLE_DURATION := 6.0
const _TAILWIND_WINDOW_DURATION := 2.0
const _TAILWIND_TRIAL_FLAG := "blizzard_tailwind_trial_complete"
const _TAILWIND_TRIAL_START_X := 1180.0
const _TAILWIND_TRIAL_FINISH_X := 1880.0
const _TAILWIND_TRIAL_MAX_Y := 660.0
const _SHELTER_ZONES: Array[Dictionary] = [
	{"name": "被埋哨塔", "rect": Rect2(740, 330, 430, 620)},
	{"name": "山脊残墙", "rect": Rect2(1610, 690, 330, 250)},
	{"name": "风廊营地", "rect": Rect2(2910, 730, 350, 250)},
	{"name": "守卫前庭", "rect": Rect2(2910, 120, 370, 250)},
	{"name": "湖畔救生棚", "rect": Rect2(5250, 740, 420, 300)},
	{"name": "雪尺水房", "rect": Rect2(6860, 260, 1190, 800)},
]

# 强风参数
@export var wind_force: float = 88.0       # 水平风力（像素/秒²）
@export var wind_direction: float = 1.0    # 1.0=向右, -1.0=向左
@export var wind_gust_interval: float = _WIND_CYCLE_DURATION

var _wind_timer: float = 0.0
var _tailwind_active: bool = true
var _tailwind_trial_active: bool = false
var _wind_status_label: Label = null

@onready var _boss2: Node2D = $FrozenGuardBoss
@onready var _portal_to_ice_cave: Area2D = $PortalToIceCave
@onready var _portal_to_ice_cave_label: Label = $PortalToIceCave/PortalLabel
@onready var _portal_to_ice_cave_collision: CollisionShape2D = $PortalToIceCave/CollisionShape2D

# BaseMap 已处理 cold_zone 扣血，cold_zone = true 在场景导出属性里设置

func _ready() -> void:
	var migrated_rest := migrate_removed_rest_respawn(
		[Vector2(1760.0, 840.0), Vector2(3040.0, 840.0)],
		["SavePoint1", "SavePointBossApproach"]
	)
	_upgrade_map_readability()
	super._ready()
	_setup_highland_rooms()
	_setup_noncombat_interaction()
	_ensure_wind_status_ui()
	_ensure_boss2_arena_layout()
	_configure_boss2_flow()
	wind_direction = -1.0
	_update_wind_status_ui()
	if migrated_rest:
		SaveSystem.save()

func _setup_noncombat_interaction() -> void:
	ensure_world_interaction({
		"name": "RaiseLakeGauge", "id": "highland_lake_gauge_raised",
		"position": Vector2(7520, 784), "display_name": "水房起绳机",
		"prompt": "收紧北岸索绳", "style": 4,
		"completion": "浮标升到了红线。身后的索道重新吃上力，能载你回北岸标尺廊了。",
	})
	ensure_world_interaction({
		"name": "CalibrateWatchtowerWindVane",
		"id": "highland_wind_vane_calibrated",
		"position": Vector2(1080, 810),
		"display_name": "哨塔风向标",
		"prompt": "校准风向标",
		"completion": "百叶转向了。每六秒，送人过峡谷的顺风从两秒延长到三秒半。",
		"style": 2,
		"gold": 24,
	})

func _process(delta: float) -> void:
	super._process(delta)   # 调用 BaseMap 寒冷扣血
	if _active_map_room_id.begins_with("rescue_"):
		_tailwind_trial_active = false
		_wind_status_label.text = "避风 · 绳场"
		return
	_update_wind(delta)
	_apply_wind(delta)
	_update_tailwind_trial()
	_update_wind_status_ui()

func get_rest_pacing_plan() -> Array[Dictionary]:
	return [
		{"from": "SavePoint1", "to": "SavePointBossApproach", "target_seconds": 125.0},
	]

func _update_wind(delta: float) -> void:
	_wind_timer += delta
	if _wind_timer >= _WIND_CYCLE_DURATION:
		_wind_timer = fmod(_wind_timer, _WIND_CYCLE_DURATION)
		wind_direction *= -1.0
	_tailwind_active = _wind_timer < _tailwind_duration()

func _tailwind_duration() -> float:
	return 3.5 if GameManager.has_story_flag("highland_wind_vane_calibrated") else _TAILWIND_WINDOW_DURATION

func _is_cold_exposed(at: Vector2) -> bool:
	return at.x >= 1180.0 and at.x < 2600.0 and at.y <= _TAILWIND_TRIAL_MAX_Y

func _apply_wind(delta: float) -> void:
	if not is_instance_valid(_player):
		return
	if _get_active_shelter_name() != "":
		return
	# 根据玩家 x 位置计算风区强度
	# x<400 = 峡谷入口（弱风×0.2），400-1400 = 斜坡风道（×0.75），
	# 1400-2600 = 裸露山脊（×1.0），2600+ = 暴风走廊（×1.15）
	var px: float = _player.global_position.x
	var zone_mult: float = 0.2
	if px > 2600.0:
		zone_mult = 0.95
	elif px > 1400.0:
		zone_mult = 0.82
	elif px > 400.0:
		zone_mult = 0.62
	var input_dir: float = Input.get_axis("move_left", "move_right")
	var applied_direction := wind_direction
	var force_multiplier := 1.0
	if _tailwind_active:
		if not is_zero_approx(input_dir):
			applied_direction = signf(input_dir)
		elif absf(_player.velocity.x) > 30.0:
			applied_direction = signf(_player.velocity.x)
		else:
			applied_direction = 1.0
		force_multiplier = 0.82
	var resistance: float = 0.4 if input_dir * applied_direction < 0 else 1.0
	_player.velocity.x += wind_force * applied_direction * resistance * zone_mult * force_multiplier * delta

func _upgrade_map_readability() -> void:
	_MAP_VISUAL_HELPER.ensure_canvas_backdrop(
		self,
		Color(0.055, 0.085, 0.145, 1.0),
		Color(0.58, 0.72, 0.88, 0.18)
	)
	_MAP_VISUAL_HELPER.add_missing_collision_visuals(self, {
		"Trench": Color(0.30, 0.46, 0.68, 1.0),
		"Final": Color(0.62, 0.78, 0.96, 1.0),
		"High": Color(0.68, 0.84, 1.0, 1.0),
		"Slope": Color(0.54, 0.70, 0.90, 1.0),
		"Wall": Color(0.20, 0.28, 0.42, 0.96),
	})
	_MAP_VISUAL_HELPER.apply_snow_covered_collision_terrain(
		self,
		_BLIZZARD_SURFACE_TEXTURE,
		Vector2(0.82, 0.82),
		0.08,
		Color(0.86, 0.96, 1.0, 0.97),
		0.46,
		28.0
	)
	_add_highland_mountain_world()
	_add_highland_route_landmarks()
	_add_landmark_silhouettes()
	_add_route_guides()
	_add_wind_shelter_visuals()

func _add_highland_mountain_world() -> void:
	if has_node("GeneratedHighlandWorld"):
		return
	var world := Node2D.new()
	world.name = "GeneratedHighlandWorld"
	world.z_index = -16
	add_child(world)
	_MAP_VISUAL_HELPER.add_handpainted_panel(
		world, "HardpackWest", _BLIZZARD_SURFACE_TEXTURE,
		Vector2(960, 800), Vector2(1950, 760), Color(0.70, 0.80, 0.94, 0.14), -12, -0.028
	)
	_MAP_VISUAL_HELPER.add_handpainted_panel(
		world, "HardpackEast", _BLIZZARD_SURFACE_TEXTURE,
		Vector2(2920, 770), Vector2(2050, 720), Color(0.66, 0.78, 0.92, 0.13), -12, 0.024
	)
	_MAP_VISUAL_HELPER.add_region_foreground_set(
		world,
		"BlizzardFlagForegroundSet",
		_BLIZZARD_FOREGROUND_TEXTURE,
		[
			{"position": Vector2(920, 580), "scale": 0.43, "z_index": -2},
			{"position": Vector2(1890, 625), "scale": 0.34, "flip_h": true, "z_index": -2},
			{"position": Vector2(3100, 560), "scale": 0.40, "z_index": -2},
		],
		2,
		Rect2(0, 80, 3800, 940),
		Color(0.86, 0.96, 1.0, 0.38)
	)

	_MAP_VISUAL_HELPER.add_painterly_backdrop(
		world,
		_HIGHLANDS_PAINTERLY_BACKDROP,
		"GeneratedHighlandPainterlyBackdrop",
		3800.0,
		535.0,
		980.0,
		Color(0.82, 0.90, 1.0, 0.44),
		-36
	)
	_MAP_VISUAL_HELPER.add_mountain_layer(
		world,
		"SleepingMainMountain",
		3800.0,
		1120.0,
		PackedVector2Array([
			Vector2(-380, 820),
			Vector2(180, 560),
			Vector2(520, 650),
			Vector2(920, 280),
			Vector2(1240, 500),
			Vector2(1680, 110),
			Vector2(2120, 470),
			Vector2(2480, 240),
			Vector2(2920, 560),
			Vector2(3340, 320),
			Vector2(4180, 720),
		]),
		Color(0.08, 0.13, 0.24, 0.88),
		-16,
		Color(0.66, 0.82, 1.0, 0.24)
	)
	_MAP_VISUAL_HELPER.add_mountain_layer(
		world,
		"WindCutFrontPeaks",
		3800.0,
		1080.0,
		PackedVector2Array([
			Vector2(-260, 900),
			Vector2(220, 730),
			Vector2(560, 835),
			Vector2(880, 600),
			Vector2(1200, 760),
			Vector2(1540, 520),
			Vector2(1880, 820),
			Vector2(2260, 610),
			Vector2(2660, 880),
			Vector2(3040, 540),
			Vector2(3440, 760),
			Vector2(4080, 620),
		]),
		Color(0.16, 0.25, 0.40, 0.92),
		-13,
		Color(0.86, 0.96, 1.0, 0.32)
	)

	for cap in [
		["MainPeakCap", Vector2(1680, 110), 130.0, 152.0],
		["LeftHornCap", Vector2(920, 280), 92.0, 116.0],
		["RightHornCap", Vector2(2480, 240), 98.0, 120.0],
		["BossPeakCap", Vector2(3340, 320), 88.0, 104.0],
	]:
		_MAP_VISUAL_HELPER.add_peak_snow_cap(
			world,
			String(cap[0]),
			cap[1],
			float(cap[2]),
			float(cap[3]),
			Color(0.92, 0.98, 1.0, 0.60),
			-11
		)

	_MAP_VISUAL_HELPER.add_snow_drift(world, "EntryCornice", Vector2(320, 890), 720.0, 82.0, Color(0.88, 0.97, 1.0, 0.25), -4)
	_MAP_VISUAL_HELPER.add_snow_drift(world, "RidgeCornice", Vector2(1460, 890), 980.0, 76.0, Color(0.88, 0.97, 1.0, 0.22), -4)
	_MAP_VISUAL_HELPER.add_snow_drift(world, "StormTrenchSnowMist", Vector2(2240, 1072), 900.0, 86.0, Color(0.75, 0.88, 1.0, 0.22), -3)
	_MAP_VISUAL_HELPER.add_snow_drift(world, "FinalPeakCornice", Vector2(3440, 842), 720.0, 72.0, Color(0.90, 0.98, 1.0, 0.26), -3)

	for spire in [
		["WindFangA", Vector2(720, 885), 60.0, 210.0],
		["WindFangB", Vector2(1320, 882), 46.0, 170.0],
		["WindFangC", Vector2(2700, 1054), 70.0, 250.0],
		["WindFangD", Vector2(3240, 840), 58.0, 190.0],
	]:
		_MAP_VISUAL_HELPER.add_ice_spire(
			world,
			String(spire[0]),
			spire[1],
			float(spire[2]),
			float(spire[3]),
			Color(0.70, 0.88, 1.0, 0.22),
			-5
		)
	_MAP_VISUAL_HELPER.add_wind_streaks(world, "HighlandBlizzardStreaks", 3800.0, 60.0, 1010.0, 74, Vector2(150.0, -38.0), Color(0.86, 0.95, 1.0, 0.17), -2)

func _add_highland_route_landmarks() -> void:
	if has_node("GeneratedHighlandRouteLandmarks"):
		return
	var landmarks := Node2D.new()
	landmarks.name = "GeneratedHighlandRouteLandmarks"
	landmarks.z_index = -2
	add_child(landmarks)

	for arch in [
		["WindGateLowerArch", Vector2(590, 860), 164.0, 146.0],
		["StormCorridorArch", Vector2(2870, 1014), 190.0, 168.0],
		["BossApproachArch", Vector2(3560, 250), 150.0, 126.0],
	]:
		_MAP_VISUAL_HELPER.add_route_arch(
			landmarks,
			String(arch[0]),
			arch[1],
			float(arch[2]),
			float(arch[3]),
			Color(0.38, 0.50, 0.66, 0.62),
			-1
		)

	for cluster in [
		["EntryWindCrystals", Vector2(700, 868), 0.70],
		["RidgeWindCrystals", Vector2(1540, 868), 0.62],
		["StormCrystals", Vector2(2600, 1048), 0.82],
		["FinalWindCrystals", Vector2(3300, 828), 0.70],
	]:
		_MAP_VISUAL_HELPER.add_crystal_cluster(
			landmarks,
			String(cluster[0]),
			cluster[1],
			float(cluster[2]),
			Color(0.72, 0.90, 1.0, 0.36),
			-1
		)

	for cairn in [
		["EntrySafeCairn", Vector2(300, 830)],
		["RidgeSafeCairn", Vector2(1720, 830)],
		["FinalSafeCairn", Vector2(3200, 830)],
		["BossExitCairn", Vector2(3740, 220)],
	]:
		_MAP_VISUAL_HELPER.add_small_cairn(
			landmarks,
			String(cairn[0]),
			cairn[1],
			Color(0.62, 0.72, 0.82, 0.90),
			1
		)

func _add_landmark_silhouettes() -> void:
	if has_node("GeneratedLandmarks"):
		return
	var landmarks := Node2D.new()
	landmarks.name = "GeneratedLandmarks"
	landmarks.z_index = -8
	add_child(landmarks)

	var distant_ridge := Polygon2D.new()
	distant_ridge.name = "DistantRidge"
	distant_ridge.polygon = PackedVector2Array([
		Vector2(-100, 760),
		Vector2(260, 560),
		Vector2(620, 680),
		Vector2(980, 470),
		Vector2(1420, 650),
		Vector2(1940, 430),
		Vector2(2520, 680),
		Vector2(3080, 500),
		Vector2(3980, 735),
		Vector2(3980, 1120),
		Vector2(-100, 1120),
	])
	distant_ridge.color = Color(0.11, 0.18, 0.29, 0.72)
	landmarks.add_child(distant_ridge)

	var storm_band := Line2D.new()
	storm_band.name = "StormBand"
	storm_band.width = 3.0
	storm_band.default_color = Color(0.78, 0.90, 1.0, 0.10)
	storm_band.points = PackedVector2Array([
		Vector2(620, 520),
		Vector2(1280, 470),
		Vector2(2040, 560),
		Vector2(2860, 500),
		Vector2(3660, 420),
	])
	landmarks.add_child(storm_band)

func _add_route_guides() -> void:
	if has_node("RouteGuides"):
		return
	var guides := Node2D.new()
	guides.name = "RouteGuides"
	guides.z_index = -2
	add_child(guides)

	_MAP_VISUAL_HELPER.add_route_line(
		guides,
		"MainSnowLine",
		PackedVector2Array([
			Vector2(220, 842),
			Vector2(620, 838),
			Vector2(1060, 832),
			Vector2(1540, 832),
			Vector2(1880, 842),
			Vector2(2200, 1020),
			Vector2(2840, 1000),
			Vector2(3200, 836),
			Vector2(3600, 796),
		]),
		Color(0.92, 0.98, 1.0, 0.46),
		3.0
	)
	_MAP_VISUAL_HELPER.add_route_line(
		guides,
		"WindColumnRoute",
		PackedVector2Array([
			Vector2(880, 690),
			Vector2(980, 604),
			Vector2(1240, 266),
			Vector2(1960, 304),
			Vector2(2620, 302),
			Vector2(3040, 268),
			Vector2(3460, 220),
			Vector2(3740, 220),
		]),
		Color(0.54, 0.88, 1.0, 0.38),
		2.4
	)
	for marker in [
		["SafeEntry", Vector2(300, 832)],
		["Workshop", Vector2(460, 808)],
		["MidShelter", Vector2(1720, 812)],
		["StormExit", Vector2(3200, 812)],
		["BossRoute", Vector2(3460, 220)],
		["IceCaveExit", Vector2(3740, 220)],
	]:
		var marker_pos: Vector2 = marker[1]
		_MAP_VISUAL_HELPER.add_waypoint_diamond(
			guides,
			String(marker[0]),
			marker_pos,
			Color(0.90, 0.98, 1.0, 0.78),
			8.5
		)

func _ensure_boss2_arena_layout() -> void:
	if has_node(_BOSS2_ARENA_LAYOUT_NAME):
		return
	var arena := Node2D.new()
	arena.name = _BOSS2_ARENA_LAYOUT_NAME
	add_child(arena)

	arena.add_child(_make_boss2_arena_rect(
		"Boss2ArenaFloor",
		Vector2(3460.0, 240.0),
		Vector2(900.0, 40.0),
		Color(0.58, 0.76, 0.96, 0.94)
	))
	arena.add_child(_make_boss2_arena_rect(
		_BOSS2_ARENA_GATE_NAME,
		Vector2(3060.0, 110.0),
		Vector2(52.0, 300.0),
		Color(0.72, 0.92, 1.0, 0.48),
		true
	))
	_add_boss2_arena_trigger(arena)
	_add_boss2_arena_visuals(arena)

func _make_boss2_arena_rect(
	node_name: String,
	node_position: Vector2,
	size: Vector2,
	color: Color,
	disabled: bool = false
) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = node_name
	body.position = node_position

	var collision := CollisionShape2D.new()
	collision.name = "Col"
	var shape := RectangleShape2D.new()
	shape.size = size
	collision.shape = shape
	collision.disabled = disabled
	body.add_child(collision)

	var visual := Polygon2D.new()
	visual.name = "Visual"
	var half_size := size * 0.5
	visual.polygon = PackedVector2Array([
		Vector2(-half_size.x, -half_size.y),
		Vector2(half_size.x, -half_size.y),
		Vector2(half_size.x, half_size.y),
		Vector2(-half_size.x, half_size.y),
	])
	visual.color = color
	visual.visible = not disabled
	visual.z_index = 3 if node_name == _BOSS2_ARENA_GATE_NAME else -1
	body.add_child(visual)
	return body

func _add_boss2_arena_trigger(arena: Node) -> void:
	var trigger := Area2D.new()
	trigger.name = _BOSS2_ARENA_TRIGGER_NAME
	trigger.position = Vector2(3150.0, 176.0)
	trigger.collision_layer = 0
	trigger.set_collision_mask_value(1, false)
	trigger.set_collision_mask_value(2, true)

	var collision := CollisionShape2D.new()
	collision.name = "CollisionShape2D"
	var shape := RectangleShape2D.new()
	shape.size = Vector2(180.0, 170.0)
	collision.shape = shape
	trigger.add_child(collision)
	trigger.body_entered.connect(_on_boss2_arena_trigger_body_entered)
	arena.add_child(trigger)

func _add_boss2_arena_visuals(arena: Node) -> void:
	_MAP_VISUAL_HELPER.add_route_arch(
		arena,
		"Boss2WindShrineArch",
		Vector2(3460.0, 240.0),
		360.0,
		190.0,
		Color(0.46, 0.62, 0.82, 0.46),
		-2
	)
	var wind_layer := Node2D.new()
	wind_layer.name = "Boss2WindLayer"
	wind_layer.position = Vector2(3080.0, 0.0)
	arena.add_child(wind_layer)
	_MAP_VISUAL_HELPER.add_wind_streaks(
		wind_layer,
		"Boss2CrossWind",
		760.0,
		20.0,
		210.0,
		18,
		Vector2(120.0, -26.0),
		Color(0.86, 0.96, 1.0, 0.20),
		-1
	)

func _configure_boss2_flow() -> void:
	if GameManager.has_story_flag(_BOSS2_DEFEATED_FLAG):
		if is_instance_valid(_boss2):
			_boss2.queue_free()
		_set_boss2_arena_locked(false)
		var trigger := _get_boss2_arena_trigger()
		if trigger != null:
			trigger.set_deferred("monitoring", false)
		_set_ice_cave_portal_unlocked(true)
		return
	_set_boss2_arena_locked(false)
	_set_ice_cave_portal_unlocked(false)
	if is_instance_valid(_boss2) and _boss2.has_signal("defeated"):
		_boss2.defeated.connect(_on_boss2_defeated, CONNECT_ONE_SHOT)

func _on_boss2_arena_trigger_body_entered(body: Node) -> void:
	if not body.is_in_group("player") or GameManager.has_story_flag(_BOSS2_DEFEATED_FLAG):
		return
	_set_boss2_arena_locked(true)
	var trigger := _get_boss2_arena_trigger()
	if trigger != null:
		trigger.set_deferred("monitoring", false)
	_record_boss2_identity()
	if not GameManager.has_story_flag(_BOSS2_INTRO_SEEN_FLAG):
		GameManager.set_story_flag(_BOSS2_INTRO_SEEN_FLAG, true)
		if is_instance_valid(_boss2) and _boss2.has_method("play_narrative_intro_pose"):
			await _boss2.play_narrative_intro_pose()
		await SceneManager.show_story_quote(_BOSS2_INTRO_QUOTE, 5.0)

func _record_boss2_identity() -> void:
	StoryLogManager.record_entry(
		_BOSS2_IDENTITY_ENTRY_ID,
		"第二守锁者：赫尔岑",
		"冻结守卫曾任风门卫长。他把盾钉在门外，不是阻止骑士上山，而是防止门后的白夜寒气借风下山。",
		"冻结守卫竞技场",
		"守锁者身份"
	)

func _on_boss2_defeated() -> void:
	GameManager.set_story_flag(_BOSS2_DEFEATED_FLAG, true)
	_set_boss2_arena_locked(false)
	_set_ice_cave_portal_unlocked(true)
	await SceneManager.show_story_quote(_BOSS2_DEFEAT_QUOTE, 4.8)

func _set_boss2_arena_locked(is_locked: bool) -> void:
	var gate := get_node_or_null("%s/%s" % [_BOSS2_ARENA_LAYOUT_NAME, _BOSS2_ARENA_GATE_NAME]) as StaticBody2D
	if gate == null:
		return
	var shape := gate.get_node_or_null("Col") as CollisionShape2D
	if shape != null:
		shape.set_deferred("disabled", not is_locked)
	var visual := gate.get_node_or_null("Visual") as Polygon2D
	if visual != null:
		visual.visible = is_locked

func _set_ice_cave_portal_unlocked(is_unlocked: bool) -> void:
	if not is_instance_valid(_portal_to_ice_cave):
		return
	_portal_to_ice_cave.set_deferred("monitoring", is_unlocked)
	_portal_to_ice_cave.set_deferred("monitorable", is_unlocked)
	if is_instance_valid(_portal_to_ice_cave_collision):
		_portal_to_ice_cave_collision.set_deferred("disabled", not is_unlocked)
	_portal_to_ice_cave.modulate = Color(1.0, 1.0, 1.0, 1.0) if is_unlocked else Color(0.55, 0.62, 0.86, 0.42)
	if is_instance_valid(_portal_to_ice_cave_label):
		_portal_to_ice_cave_label.text = "► 前往地下冰窟" if is_unlocked else "击败冻结守卫后开启"
	if is_unlocked and _portal_to_ice_cave.has_method("refresh_requirement_display"):
		_portal_to_ice_cave.call_deferred("refresh_requirement_display")

func _get_boss2_arena_trigger() -> Area2D:
	return get_node_or_null("%s/%s" % [_BOSS2_ARENA_LAYOUT_NAME, _BOSS2_ARENA_TRIGGER_NAME]) as Area2D

func _setup_highland_rooms() -> void:
	var definitions: Array[Dictionary] = [
		{
			"id": "buried_watchtower",
			"name": "被埋哨塔",
			"landmark": "半埋塔楼、守锁工坊与冰刃藏室",
			"challenge": "取得冰刃，确认哨塔曾监视山顶封印",
			"challenge_flag": "hidden_cache_watchtower",
			"rect": Rect2(0, -180, 1000, 1340),
			"camera": Rect2(0, -180, 1500, 1180),
			"exits": [
				make_room_exit("watchtower_to_glacier", Vector2(40, 840), "left", "glacier_maze", "portal"),
				make_room_exit("watchtower_to_crosswind", Vector2(1000, 840), "right", "crosswind_corridor", "main"),
			],
		},
		{
			"id": "crosswind_corridor",
			"name": "横风长廊",
			"landmark": "残墙避风点与六秒风向标",
			"challenge": "登上高路，在两秒顺风窗内穿越整段长廊",
			"challenge_flag": _TAILWIND_TRIAL_FLAG,
			"rect": Rect2(1000, -180, 900, 1340),
			"camera": Rect2(600, -180, 1760, 1180),
			"exits": [
				make_room_exit("crosswind_to_watchtower", Vector2(1000, 840), "left", "buried_watchtower", "main"),
				make_room_exit("crosswind_to_rift", Vector2(1900, 840), "right", "wind_column_rift", "main"),
			],
		},
		{
			"id": "wind_column_rift",
			"name": "风柱裂口",
			"landmark": "暴风沟底、三段风柱与上下合流线",
			"challenge": "利用风柱离开沟底，不被横风推回低路",
			"rect": Rect2(1900, -180, 1000, 1340),
			"camera": Rect2(1500, -180, 1800, 1340),
			"exits": [
				make_room_exit("rift_to_crosswind", Vector2(1900, 840), "left", "crosswind_corridor", "main"),
				make_room_exit("rift_to_antechamber", Vector2(2900, 840), "right", "guard_antechamber", "main"),
				make_room_exit("rift_to_gate_high", Vector2(2900, 360), "right", "second_lock_wind_gate", "branch"),
			],
		},
		{
			"id": "guard_antechamber",
			"name": "守卫前庭",
			"landmark": "背风营地、Boss前工坊与封冰捷径门",
			"challenge": "在背风面整备，放下返回哨塔的捷径，再上风门",
			"challenge_flag": "watchtower_frontcourt_shortcut",
			"rect": Rect2(2900, 360, 900, 800),
			"camera": Rect2(2500, 120, 1300, 1040),
			"exits": [
				make_room_exit("antechamber_to_rift", Vector2(2900, 840), "left", "wind_column_rift", "main"),
				make_room_exit("antechamber_to_gate", Vector2(3040, 360), "up", "second_lock_wind_gate", "boss"),
				make_room_exit("antechamber_to_lake", Vector2(3800, 732), "right", "lake_inlet", "branch"),
				make_room_exit("antechamber_shortcut", Vector2(3000, 820), "left", "buried_watchtower", "shortcut", "冰刃", "watchtower_frontcourt_shortcut"),
			],
		},
		{
			"id": "second_lock_wind_gate",
			"name": "第二锁风门",
			"landmark": "风门神龛与冻结守卫竞技场",
			"challenge": "击败冻结守卫，取得雪镜升级零件",
			"challenge_flag": _BOSS2_DEFEATED_FLAG,
			"rect": Rect2(2900, -180, 900, 540),
			"camera": Rect2(2900, -180, 900, 940),
			"exits": [
				make_room_exit("gate_to_rift", Vector2(2900, 360), "left", "wind_column_rift", "branch"),
				make_room_exit("gate_to_antechamber", Vector2(3040, 360), "down", "guard_antechamber", "boss"),
				make_room_exit("gate_to_cave", Vector2(3740, 240), "right", "ice_cave", "portal"),
			],
		},
	]
	definitions.append_array([
		{"id":"lake_inlet", "name":"溢洪堤", "landmark":"放绳旗、堤背雪坡与西岸标尺", "challenge":"沿水尺下到湖底，辨认头顶的北岸回路",
		 "rect":Rect2(3800,-180,1000,1380), "camera":Rect2(3460,-100,1740,1300),
		 "exits":[make_room_exit("inlet_to_guard",Vector2(3800,732),"left","guard_antechamber","branch"),
			make_room_exit("inlet_to_basin",Vector2(4800,862),"right","gauge_basin","main")]},
		{"id":"gauge_basin", "name":"测雪湖盆", "landmark":"三跨高栈、冻湖水尺与湖畔救生棚", "challenge":"在救生棚补给，沿冻湖找到东岸水房",
		 "rect":Rect2(4800,595,2240,605), "camera":Rect2(4480,140,2880,1060),
		 "exits":[make_room_exit("basin_to_inlet",Vector2(4800,862),"left","lake_inlet","main"),
			make_room_exit("basin_to_station",Vector2(7040,881),"right","gauge_station","main")]},
		{"id":"gauge_traverse", "name":"北岸标尺廊", "landmark":"凌空测量栈桥与巡山人手簿", "challenge":"取回旧手簿，顺着西端雪舌滑回溢洪堤", "challenge_flag":"highland_survey_fieldbook",
		 "rect":Rect2(4800,-180,2240,775), "camera":Rect2(4480,-180,2890,1180),
		 "exits":[make_room_exit("gallery_drop_west",Vector2(4800,563),"left","lake_inlet","branch"),
			make_room_exit("gallery_to_lift",Vector2(7010,448),"down","gauge_station","shortcut","","highland_lake_gauge_raised")]},
		{"id":"gauge_station", "name":"雪尺水房", "landmark":"暖窗水房、起绳机与湖面浮标", "challenge":"收紧索绳，乘索道沿北岸高路折返", "challenge_flag":"highland_lake_gauge_raised",
		 "rect":Rect2(7040,-180,1060,1380), "camera":Rect2(6630,-160,1470,1360),
		 "exits":[make_room_exit("station_to_basin",Vector2(7040,881),"left","gauge_basin","main"),
			make_room_exit("station_to_gallery",Vector2(7430,790),"up","gauge_traverse","shortcut","","highland_lake_gauge_raised")]},
	])
	setup_map_rooms(definitions)

func _get_active_shelter_name() -> String:
	if not is_instance_valid(_player):
		return ""
	for shelter in _SHELTER_ZONES:
		var shelter_rect: Rect2 = shelter["rect"]
		if shelter_rect.has_point(_player.global_position):
			return String(shelter["name"])
	return ""

func _ensure_wind_status_ui() -> void:
	if _wind_status_label != null:
		return
	var layer := CanvasLayer.new()
	layer.name = "WindStatusLayer"
	layer.layer = 84
	add_child(layer)
	_wind_status_label = Label.new()
	_wind_status_label.name = "WindStatus"
	_wind_status_label.anchor_left = 1.0
	_wind_status_label.anchor_right = 1.0
	_wind_status_label.offset_left = -250.0
	_wind_status_label.offset_top = 226.0
	_wind_status_label.offset_right = -18.0
	_wind_status_label.offset_bottom = 254.0
	_wind_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_wind_status_label.add_theme_font_size_override("font_size", 15)
	_wind_status_label.add_theme_constant_override("outline_size", 4)
	_wind_status_label.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.11, 0.94))
	var ui_font := SceneManager.get_ui_font()
	if ui_font != null:
		_wind_status_label.add_theme_font_override("font", ui_font)
	layer.add_child(_wind_status_label)

func _update_wind_status_ui() -> void:
	if _wind_status_label == null:
		return
	var shelter_name := _get_active_shelter_name()
	if not shelter_name.is_empty():
		_wind_status_label.text = "避风 · %s" % shelter_name
		_wind_status_label.add_theme_color_override("font_color", Color(0.62, 1.0, 0.80, 0.98))
		return
	var exposure := "寒脊 · " if is_instance_valid(_player) and _is_cold_exposed(_player.position) and not EquipmentManager.is_cold_proof() else ""
	if _tailwind_active:
		var remaining := maxf(_tailwind_duration() - _wind_timer, 0.0)
		_wind_status_label.text = exposure + "顺风窗口  %.1fs" % remaining
		_wind_status_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.40, 0.98))
		return
	var remaining := maxf(_WIND_CYCLE_DURATION - _wind_timer, 0.0)
	_wind_status_label.text = exposure + "横风  %.1fs" % remaining
	_wind_status_label.add_theme_color_override("font_color", Color(0.66, 0.88, 1.0, 0.96))

func _update_tailwind_trial() -> void:
	if not is_instance_valid(_player) or GameManager.has_story_flag(_TAILWIND_TRIAL_FLAG):
		return
	if not _tailwind_active:
		_tailwind_trial_active = false
		return
	var px := _player.global_position.x
	var is_on_high_route := _player.global_position.y <= _TAILWIND_TRIAL_MAX_Y
	if not _tailwind_trial_active:
		if px >= _TAILWIND_TRIAL_START_X and px <= _TAILWIND_TRIAL_START_X + 120.0 \
				and is_on_high_route and _get_active_shelter_name().is_empty() \
				and _player.velocity.x >= 140.0:
			_tailwind_trial_active = true
		return
	if px >= _TAILWIND_TRIAL_FINISH_X and is_on_high_route:
		_tailwind_trial_active = false
		complete_tailwind_trial()
	elif not is_on_high_route or not _get_active_shelter_name().is_empty() \
			or px < _TAILWIND_TRIAL_START_X - 40.0 or _player.velocity.x < -20.0:
		_tailwind_trial_active = false

func complete_tailwind_trial(
	persist_progress: bool = true,
	show_notification: bool = true
) -> bool:
	if GameManager.has_story_flag(_TAILWIND_TRIAL_FLAG):
		return false
	GameManager.set_story_flag(_TAILWIND_TRIAL_FLAG, true)
	GameManager.add_gold(40)
	GameManager.gain_exp(80)
	if show_notification:
		NotificationManager.show_item_acquired(
			"顺风穿廊",
			"你在风向改变前穿过了整段高路。\n+40 G  +80 EXP"
		)
	if persist_progress:
		SaveSystem.save()
	return true

func _add_wind_shelter_visuals() -> void:
	if has_node("GeneratedWindShelters"):
		return
	var shelters := Node2D.new()
	shelters.name = "GeneratedWindShelters"
	shelters.z_index = -1
	add_child(shelters)
	for shelter in [
		["RidgeShelterArch", Vector2(1760, 880), 238.0, 132.0],
		["CorridorShelterArch", Vector2(3040, 880), 252.0, 140.0],
		["AntechamberShelterArch", Vector2(3060, 240), 250.0, 126.0],
	]:
		_MAP_VISUAL_HELPER.add_route_arch(
			shelters,
			String(shelter[0]),
			shelter[1],
			float(shelter[2]),
			float(shelter[3]),
			Color(0.28, 0.43, 0.56, 0.78),
			1
		)
	for label in [
		["RidgeShelterLabel", Vector2(1760, 720), "避风"],
		["CorridorShelterLabel", Vector2(3040, 716), "避风"],
		["AntechamberShelterLabel", Vector2(3060, 90), "避风"],
	]:
		_MAP_VISUAL_HELPER.add_world_label(
			shelters,
			String(label[0]),
			label[1],
			String(label[2]),
			Color(0.62, 1.0, 0.82, 0.94),
			120.0,
			13,
			3
		)
