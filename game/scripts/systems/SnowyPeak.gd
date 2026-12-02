extends "res://scripts/systems/BaseMap.gd"
# 雪山顶峰 — 逆风攀顶 + Boss后飞速下山
# Zone1-3 (x<DESCENT_X): 强双向极风，玩家逆势爬升
# Zone4  (x>=DESCENT_X): 微风顺向助推，配合下坡形成爽快冲刺感

const _MAP_VISUAL_HELPER := preload("res://scripts/systems/MapVisualHelper.gd")
const _WIND_COLUMN_SCENE := preload("res://scenes/systems/WindColumn.tscn")
const _GENERATED_PEAK_BACKGROUND_PATH := "res://assets/generated/backgrounds/snow_mountain_parallax_dawn.png"
const _SUMMIT_SURFACE_TEXTURE := "res://assets/generated/terrain/summit_dawn_surface.png"
const _SUMMIT_FOREGROUND_TEXTURE := "res://assets/generated/foregrounds/summit_crown_foreground.png"
const _MAP_WIDTH := 8000.0

@export var peak_wind_force: float = 160.0    # Zone1-3 极风
@export var descent_wind_force: float = 30.0  # Zone4 顺风下山
const DESCENT_START_X: float = 4100.0
const _PEAK_WIND_END_X := 2400.0
const _FINAL_BOSS_DEFEATED_FLAG := "final_boss_defeated"
const _FINAL_BOSS_INTRO_SEEN_FLAG := "final_boss_intro_seen"
const _FINAL_BOSS_INTRO_QUOTE := "你还是踩着旧雪上来了。不是为冠，不是为恨，只因山下的火已经比风先冷。\n王只是风替我留下的名字。我留在这里，不过是最后一扇门。"
const _FINAL_BOSS_IDENTITY_ENTRY_ID := "snow_king_last_gate_identity"
const _FINAL_ARENA_LAYOUT_NAME := "GeneratedFinalBossArenaLayout"
const _FINAL_ENTRY_GATE_NAME := "FinalBossEntryGate"
const _FINAL_EXIT_GATE_NAME := "FinalBossExitGate"
const _FINAL_ARENA_TRIGGER_NAME := "FinalBossArenaTrigger"
const _FINAL_ARENA_LOCK_START_X := 2910.0
const _FINAL_ARENA_LOCK_END_X := 4070.0
const _DESCENT_TRIAL_FLAG := "summit_high_snow_line_complete"
const _DESCENT_TRIAL_START_X := 4140.0
const _DESCENT_TRIAL_START_WINDOW_END_X := 4420.0
const _DESCENT_TRIAL_FINISH_X := 7600.0
const _DESCENT_TRIAL_TIME_LIMIT := 15.0
const _DESCENT_TRIAL_MIN_START_SPEED := 300.0
const _ENDING_QUOTE_DURATION := 3.8
const _ENDING_QUOTES: Array[String] = [
	"王冠落地。守了半生门的人，第一次让风从身边过去。",
	"你等了一会儿。山下响了两声铃。\n师父说过：一声是问路。两声，是有人等你回来。"
]

var _wind_dir: float = 1.0
var _wind_timer: float = 0.0
var _final_boss_fight_active: bool = false
var _ending_sequence_started: bool = false
var _victory_cg_triggered: bool = false
var _final_ending_visuals: Node2D = null
var _descent_trial_active := false
var _descent_trial_elapsed := 0.0
var _descent_status_label: Label = null

@onready var _snow_king: Node2D = $SnowKingBoss
@onready var _post_boss_savepoints: Array[Area2D] = []
@onready var _exit_portal: Area2D = $PortalExit
@onready var _exit_portal_label: Label = $PortalExit/PortalLabel
@onready var _exit_portal_collision: CollisionShape2D = $PortalExit/CollisionShape2D

func _ready() -> void:
	_upgrade_peak_readability()
	super._ready()
	_setup_peak_rooms()
	_setup_noncombat_interaction()
	_ensure_final_boss_arena_layout()
	_ensure_descent_route_options()
	_ensure_descent_status_ui()
	_ensure_final_ending_visuals()
	_configure_final_boss_flow()
	if not _exit_portal.body_entered.is_connected(_on_exit_portal_reached):
		_exit_portal.body_entered.connect(_on_exit_portal_reached)

func _setup_noncombat_interaction() -> void:
	ensure_world_interaction({
		"name": "StartDescentCableWinch",
		"id": "summit_cable_winch_started",
		"position": Vector2(4240, 610),
		"display_name": "新雪道缆车总闸",
		"prompt": "启动总闸",
		"completion": "两段缆车从谷底重新启动，安全下山线已经可以使用。",
		"style": 4,
	})

func _process(delta: float) -> void:
	super._process(delta)
	if _active_map_room_id.begins_with("rescue_"):
		return
	if not is_instance_valid(_player):
		return
	var px: float = _player.global_position.x
	if px < _PEAK_WIND_END_X and not GameManager.has_story_flag(_FINAL_BOSS_DEFEATED_FLAG):
		# Zone1-3: 强风双向交替，顶风时降低加速
		_wind_timer += delta
		if _wind_timer >= 4.0:
			_wind_timer = 0.0
			_wind_dir *= -1.0
		var input_dir: float = Input.get_axis("move_left", "move_right")
		var resistance: float = 0.28 if input_dir * _wind_dir < 0.0 else 1.0
		_player.velocity.x += peak_wind_force * _wind_dir * resistance * delta
	elif px >= DESCENT_START_X:
		# Zone4: 微风向右，助力下山（不对抗）
		_player.velocity.x += descent_wind_force * delta
	_update_descent_trial(delta)
	_update_descent_status_ui()
	_update_final_boss_containment()

func _is_cold_exposed(at: Vector2) -> bool:
	return not GameManager.has_story_flag(_FINAL_BOSS_DEFEATED_FLAG) and at.x > 800.0 and at.x < _PEAK_WIND_END_X and at.y < 580.0

func get_rest_pacing_plan() -> Array[Dictionary]:
	return [
		{"from": "SavePoint1", "to": "SavePoint3", "target_seconds": 140.0},
	]

func _upgrade_peak_readability() -> void:
	_MAP_VISUAL_HELPER.ensure_canvas_backdrop(
		self,
		Color(0.045, 0.070, 0.125, 1.0),
		Color(0.58, 0.74, 0.92, 0.18)
	)
	_add_peak_macro_world()
	_MAP_VISUAL_HELPER.add_missing_collision_visuals(self, {
		"Boss": Color(0.74, 0.88, 1.0, 0.97),
		"Summit": Color(0.66, 0.82, 0.98, 0.97),
		"Ridge": Color(0.48, 0.66, 0.88, 0.96),
		"Base": Color(0.42, 0.58, 0.78, 0.96),
		"Slope": Color(0.56, 0.72, 0.92, 0.97),
		"Descent": Color(0.62, 0.80, 0.98, 0.97),
		"Valley": Color(0.50, 0.66, 0.84, 0.96),
		"Shelf": Color(0.64, 0.82, 1.0, 0.96),
		"Wall": Color(0.16, 0.22, 0.34, 0.96),
	})
	_MAP_VISUAL_HELPER.apply_snow_covered_collision_terrain(
		self,
		_SUMMIT_SURFACE_TEXTURE,
		Vector2(0.86, 0.86),
		0.095,
		Color(0.88, 0.97, 1.0, 0.98),
		0.54,
		32.0
	)
	_add_peak_route_guides()

func _add_peak_macro_world() -> void:
	if has_node("GeneratedPeakWorld"):
		return
	var world := Node2D.new()
	world.name = "GeneratedPeakWorld"
	world.z_index = -18
	add_child(world)
	_MAP_VISUAL_HELPER.add_handpainted_panel(
		world, "SummitDawnWest", _SUMMIT_SURFACE_TEXTURE,
		Vector2(1700, 760), Vector2(3400, 820), Color(0.84, 0.92, 1.0, 0.16), -13, -0.018
	)
	_MAP_VISUAL_HELPER.add_handpainted_panel(
		world, "SummitDawnEast", _SUMMIT_SURFACE_TEXTURE,
		Vector2(5800, 760), Vector2(4500, 840), Color(0.94, 0.88, 0.72, 0.12), -13, 0.016
	)
	_MAP_VISUAL_HELPER.add_region_foreground_set(
		world,
		"SummitCrownForegroundSet",
		_SUMMIT_FOREGROUND_TEXTURE,
		[
			{"position": Vector2(1160, 570), "scale": 0.34, "z_index": -2},
			{"position": Vector2(3500, 190), "scale": 0.46, "z_index": -2},
			{"position": Vector2(6120, 580), "scale": 0.36, "flip_h": true, "z_index": -2},
		],
		4,
		Rect2(0, 40, _MAP_WIDTH, 900),
		Color(1.0, 0.86, 0.52, 0.42)
	)
	_add_generated_peak_background(world)

	_MAP_VISUAL_HELPER.add_mountain_layer(
		world,
		"FinalMassifBack",
		_MAP_WIDTH,
		1180.0,
		PackedVector2Array([
			Vector2(-420, 940),
			Vector2(260, 760),
			Vector2(760, 820),
			Vector2(1320, 520),
			Vector2(1840, 760),
			Vector2(2440, 420),
			Vector2(3060, 640),
			Vector2(3300, 80),
			Vector2(3740, 520),
			Vector2(4560, 740),
			Vector2(5300, 430),
			Vector2(6100, 720),
			Vector2(6860, 460),
			Vector2(8480, 860),
		]),
		Color(0.075, 0.115, 0.205, 0.88),
		-18,
		Color(0.72, 0.88, 1.0, 0.24)
	)
	_MAP_VISUAL_HELPER.add_mountain_layer(
		world,
		"KnifeRidgeFront",
		_MAP_WIDTH,
		1120.0,
		PackedVector2Array([
			Vector2(-360, 980),
			Vector2(420, 870),
			Vector2(940, 680),
			Vector2(1460, 840),
			Vector2(2120, 620),
			Vector2(2760, 780),
			Vector2(3260, 310),
			Vector2(3860, 660),
			Vector2(4380, 900),
			Vector2(5000, 540),
			Vector2(5880, 850),
			Vector2(6520, 610),
			Vector2(7240, 980),
			Vector2(8400, 800),
		]),
		Color(0.13, 0.22, 0.36, 0.92),
		-15,
		Color(0.90, 0.98, 1.0, 0.34)
	)

	for cap in [
		["CrownSummitCap", Vector2(3300, 80), 210.0, 236.0],
		["LeftRidgeCap", Vector2(2440, 420), 120.0, 150.0],
		["CableHighCapA", Vector2(5300, 430), 140.0, 165.0],
		["CableHighCapB", Vector2(6860, 460), 135.0, 158.0],
	]:
		_MAP_VISUAL_HELPER.add_peak_snow_cap(
			world,
			String(cap[0]),
			cap[1],
			float(cap[2]),
			float(cap[3]),
			Color(0.92, 0.98, 1.0, 0.56),
			-12
		)

	for drift in [
		["BaseSnowShelf", Vector2(520, 902), 960.0, 82.0],
		["RidgeSnowLedge", Vector2(1800, 764), 1080.0, 78.0],
		["SummitSnowCrown", Vector2(3320, 342), 1280.0, 88.0],
		["ValleyMistA", Vector2(4680, 790), 780.0, 78.0],
		["ValleyMistB", Vector2(6060, 748), 820.0, 74.0],
		["FinalRunoutMist", Vector2(7500, 966), 980.0, 84.0],
	]:
		_MAP_VISUAL_HELPER.add_snow_drift(
			world,
			String(drift[0]),
			drift[1],
			float(drift[2]),
			float(drift[3]),
			Color(0.86, 0.96, 1.0, 0.22),
			-5
		)

	for spire in [
		["SummitFangA", Vector2(3120, 334), 64.0, 190.0],
		["SummitFangB", Vector2(3740, 334), 72.0, 220.0],
		["ValleyFangA", Vector2(4480, 778), 54.0, 160.0],
		["ValleyFangB", Vector2(6200, 736), 62.0, 180.0],
		["RunoutFang", Vector2(7920, 958), 48.0, 150.0],
	]:
		_MAP_VISUAL_HELPER.add_ice_spire(
			world,
			String(spire[0]),
			spire[1],
			float(spire[2]),
			float(spire[3]),
			Color(0.76, 0.92, 1.0, 0.24),
			-4
		)
	_MAP_VISUAL_HELPER.add_wind_streaks(world, "PeakJetstream", _MAP_WIDTH, 70.0, 960.0, 96, Vector2(190.0, -46.0), Color(0.86, 0.95, 1.0, 0.16), -2)

func _add_generated_peak_background(parent: Node2D) -> void:
	var texture := _load_png_texture(_GENERATED_PEAK_BACKGROUND_PATH)
	if texture == null:
		return
	var sprite := Sprite2D.new()
	sprite.name = "GeneratedDawnMassifImage"
	sprite.texture = texture
	sprite.centered = true
	sprite.position = Vector2(_MAP_WIDTH * 0.5, 430.0)
	sprite.scale = Vector2(4.35, 1.30)
	sprite.modulate = Color(0.78, 0.90, 1.0, 0.42)
	sprite.z_index = -30
	parent.add_child(sprite)

func _load_png_texture(path: String) -> Texture2D:
	return load(path) as Texture2D

func _add_peak_route_guides() -> void:
	if has_node("PeakRouteGuides"):
		return
	var guides := Node2D.new()
	guides.name = "PeakRouteGuides"
	guides.z_index = -2
	add_child(guides)

	_MAP_VISUAL_HELPER.add_route_line(
		guides,
		"AscentRoute",
		PackedVector2Array([
			Vector2(160, 862),
			Vector2(760, 720),
			Vector2(1300, 862),
			Vector2(1840, 742),
			Vector2(2500, 520),
			Vector2(3060, 260),
			Vector2(3420, 300),
		]),
		Color(0.92, 0.98, 1.0, 0.42),
		3.0
	)
	_MAP_VISUAL_HELPER.add_route_line(
		guides,
		"DescentRoute",
		PackedVector2Array([
			Vector2(3700, 300),
			Vector2(4380, 760),
			Vector2(4620, 740),
			Vector2(4900, 400),
			Vector2(5900, 720),
			Vector2(6060, 700),
			Vector2(6500, 440),
			Vector2(7340, 920),
			Vector2(7800, 865),
		]),
		Color(1.0, 0.90, 0.42, 0.36),
		2.6
	)
	for marker in [
		["BaseCampMark", Vector2(300, 860), Color(0.92, 0.98, 1.0, 0.72)],
		["RidgeShelterMark", Vector2(2500, 520), Color(0.92, 0.98, 1.0, 0.70)],
		["SummitGateMark", Vector2(3060, 260), Color(1.0, 0.88, 0.36, 0.72)],
		["KingArenaMark", Vector2(3420, 300), Color(1.0, 0.62, 0.32, 0.78)],
		["CableAStationMark", Vector2(4620, 740), Color(0.82, 0.96, 1.0, 0.70)],
		["CableBStationMark", Vector2(6060, 700), Color(0.82, 0.96, 1.0, 0.70)],
		["RunoutMark", Vector2(7340, 920), Color(1.0, 0.90, 0.38, 0.76)],
	]:
		_MAP_VISUAL_HELPER.add_waypoint_diamond(guides, String(marker[0]), marker[1], marker[2], 9.0)

func _configure_final_boss_flow() -> void:
	if GameManager.has_story_flag(_FINAL_BOSS_DEFEATED_FLAG):
		_final_boss_fight_active = false
		_ending_sequence_started = true
		if is_instance_valid(_snow_king):
			_snow_king.queue_free()
		_set_final_boss_gate_locked(_FINAL_ENTRY_GATE_NAME, false)
		_set_final_boss_gate_locked(_FINAL_EXIT_GATE_NAME, false)
		var trigger := _get_final_boss_trigger()
		if trigger != null:
			trigger.set_deferred("monitoring", false)
		_set_post_boss_savepoints_enabled(true)
		_set_exit_portal_unlocked(true)
		_set_final_ending_visuals_visible(true)
		return
	_final_boss_fight_active = false
	_ending_sequence_started = false
	_set_final_boss_gate_locked(_FINAL_ENTRY_GATE_NAME, false)
	_set_final_boss_gate_locked(_FINAL_EXIT_GATE_NAME, true)
	_set_post_boss_savepoints_enabled(false)
	_set_exit_portal_unlocked(false)
	_set_final_ending_visuals_visible(false)
	if is_instance_valid(_snow_king) and _snow_king.has_signal("defeated"):
		_snow_king.defeated.connect(_on_final_boss_defeated, CONNECT_ONE_SHOT)

func _setup_peak_rooms() -> void:
	var definitions: Array[Dictionary] = [
		{
			"id": "pilgrimage_ridge",
			"name": "朝圣山脊",
			"landmark": "顶峰营地、卡宾锁槽与第一道逆风脊",
			"challenge": "穿过卡宾锁槽，在风柱间建立稳定攀登节奏",
			"challenge_flag": "",
			"rect": Rect2(0, -160, 1200, 1280),
			"camera": Rect2(0, -160, 1600, 1160),
			"exits": [
				make_room_exit("ridge_to_cave", Vector2(40, 785), "left", "ice_cave", "portal"),
				make_room_exit("ridge_to_steps", Vector2(1200, 820), "right", "crown_steps", "main"),
			],
		},
		{
			"id": "crown_steps",
			"name": "王冠阶",
			"landmark": "裸露刀脊、断冠石阶与三段上升气流",
			"challenge": "在交替风中完成最后一段纵向攀升",
			"challenge_flag": "",
			"rect": Rect2(1200, -160, 1200, 1280),
			"camera": Rect2(800, -160, 2000, 1160),
			"exits": [
				make_room_exit("steps_to_ridge", Vector2(1200, 820), "left", "pilgrimage_ridge", "main"),
				make_room_exit("steps_to_antechamber", Vector2(2400, 600), "right", "throne_antechamber", "main"),
			],
		},
		{
			"id": "throne_antechamber",
			"name": "王座前庭",
			"landmark": "最后存档石、补给旗与断冠碑",
			"challenge": "在唯一终局休息节点整理状态，读完最后门碑",
			"challenge_flag": _FINAL_BOSS_INTRO_SEEN_FLAG,
			"rect": Rect2(2400, -160, 450, 1280),
			"camera": Rect2(2050, -160, 1450, 1040),
			"exits": [
				make_room_exit("antechamber_to_steps", Vector2(2400, 600), "left", "crown_steps", "main"),
				make_room_exit("antechamber_to_arena", Vector2(2850, 320), "right", "snow_king_arena", "boss"),
			],
		},
		{
			"id": "snow_king_arena",
			"name": "雪王竞技场",
			"landmark": "断裂王座、双重封门与最后一扇门",
			"challenge": "在封闭大竞技场击败雪山之王",
			"challenge_flag": _FINAL_BOSS_DEFEATED_FLAG,
			"rect": Rect2(2850, -160, 1250, 1280),
			"camera": Rect2(2750, -160, 1450, 1040),
			"exits": [
				make_room_exit("arena_to_antechamber", Vector2(2850, 320), "left", "throne_antechamber", "boss"),
				make_room_exit("arena_to_descent", Vector2(4100, 560), "right", "new_snow_descent", "boss", "击败雪山之王"),
			],
		},
		{
			"id": "new_snow_descent",
			"name": "新雪道下山",
			"landmark": "双缆车站、雪势喷流与山脚新路标",
			"challenge": "选择安全缆车线，或在15秒内完成高雪势线",
			"challenge_flag": _DESCENT_TRIAL_FLAG,
			"rect": Rect2(4100, -160, 3900, 1280),
			"camera": Rect2(3700, -160, 4300, 1280),
			"exits": [
				make_room_exit("descent_to_arena", Vector2(4100, 560), "left", "snow_king_arena", "boss", "击败雪山之王"),
				make_room_exit("descent_to_victory", Vector2(7800, 865), "right", "ending_village", "portal"),
			],
		},
	]
	for room in definitions:
		if room.id=="new_snow_descent":
			room.exits.append(make_room_exit("descent_to_ribbon",Vector2(5090,326),"up","summit_ribbon","branch"))
	definitions.append({"id":"summit_ribbon","name":"归乡旗栈","landmark":"两列风绳中间的断栈","challenge":"沿高线跨过缺口，或落回风谷",
		"rect":Rect2(5080,140,1230,267),"camera":Rect2(4510,20,2330,1000),
		"exits":[make_room_exit("ribbon_to_descent",Vector2(6300,439),"down","new_snow_descent","main")]})
	setup_map_rooms(definitions)

func _ensure_descent_route_options() -> void:
	if has_node("GeneratedDescentRoutes"):
		return
	var routes := Node2D.new()
	routes.name = "GeneratedDescentRoutes"
	add_child(routes)
	for column_data in [
		["HighSnowJetA", Vector2(4380, 610)],
		["HighSnowJetB", Vector2(6000, 590)],
	]:
		var column := _WIND_COLUMN_SCENE.instantiate()
		column.name = String(column_data[0])
		column.position = column_data[1]
		column.lift_speed = -760.0
		column.horizontal_force = 80.0
		column.max_horizontal_speed = 900.0
		routes.add_child(column)
	# A quiet upper line for the ride home. A missed hop feeds the existing wind valley.
	for segment in [[Vector2(5090,326),PackedVector2Array([Vector2.ZERO,Vector2(235,-18),Vector2(465,-7),Vector2(645,21)])],
			[Vector2(5850,358),PackedVector2Array([Vector2.ZERO,Vector2(145,11),Vector2(290,40),Vector2(455,82)])]]:
		var rail := preload("res://scripts/systems/SnowCrossing.gd").new()
		rail.position = segment[0]
		rail.profile = segment[1]
		rail.rope_rail = true
		routes.add_child(rail)
	for marker in [
		["HighSnowJetMarkA", Vector2(4380, 742)],
		["HighSnowJetMarkB", Vector2(6000, 706)],
	]:
		_MAP_VISUAL_HELPER.add_waypoint_diamond(
			routes,
			String(marker[0]),
			marker[1],
			Color(1.0, 0.82, 0.34, 0.92),
			11.0
		)

func _ensure_descent_status_ui() -> void:
	if _descent_status_label != null:
		return
	var layer := CanvasLayer.new()
	layer.name = "DescentStatusLayer"
	layer.layer = 84
	add_child(layer)
	_descent_status_label = Label.new()
	_descent_status_label.name = "DescentStatus"
	_descent_status_label.anchor_left = 1.0
	_descent_status_label.anchor_right = 1.0
	_descent_status_label.offset_left = -280.0
	_descent_status_label.offset_top = 226.0
	_descent_status_label.offset_right = -18.0
	_descent_status_label.offset_bottom = 254.0
	_descent_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_descent_status_label.add_theme_font_size_override("font_size", 21)
	_descent_status_label.add_theme_constant_override("outline_size", 4)
	_descent_status_label.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.10, 0.94))
	var ui_font := SceneManager.get_ui_font()
	if ui_font != null:
		_descent_status_label.add_theme_font_override("font", ui_font)
	layer.add_child(_descent_status_label)
	_update_descent_status_ui()

func _update_descent_trial(delta: float) -> void:
	if not is_instance_valid(_player) or not GameManager.has_story_flag(_FINAL_BOSS_DEFEATED_FLAG):
		return
	if GameManager.has_story_flag(_DESCENT_TRIAL_FLAG):
		_descent_trial_active = false
		return
	var px := _player.global_position.x
	if not _descent_trial_active:
		if px >= _DESCENT_TRIAL_START_X and px <= _DESCENT_TRIAL_START_WINDOW_END_X \
				and _player.velocity.x >= _DESCENT_TRIAL_MIN_START_SPEED:
			_descent_trial_active = true
			_descent_trial_elapsed = 0.0
		return
	_descent_trial_elapsed += delta
	if px >= _DESCENT_TRIAL_FINISH_X and _descent_trial_elapsed <= _DESCENT_TRIAL_TIME_LIMIT:
		complete_descent_trial()
	elif _descent_trial_elapsed > _DESCENT_TRIAL_TIME_LIMIT or _player.velocity.x < -20.0:
		_descent_trial_active = false
		GameManager.developer_status_message = "高雪势线超时：可从王座后自动存档重试"

func complete_descent_trial(
	persist_progress: bool = true,
	show_notification: bool = true
) -> bool:
	if GameManager.has_story_flag(_DESCENT_TRIAL_FLAG):
		return false
	_descent_trial_active = false
	GameManager.set_story_flag(_DESCENT_TRIAL_FLAG, true)
	GameManager.add_gold(100)
	GameManager.gain_exp(200)
	if show_notification:
		NotificationManager.show_item_acquired(
			"高雪势线",
			"你借两道喷流越过缆车等待，在新雪道留下第一条完整切线。\n+100 G  +200 EXP"
		)
	if persist_progress:
		SaveSystem.save()
	return true

func _update_descent_status_ui() -> void:
	if _descent_status_label == null or not is_instance_valid(_player):
		return
	var on_descent := _player.global_position.x >= DESCENT_START_X \
		and GameManager.has_story_flag(_FINAL_BOSS_DEFEATED_FLAG)
	_descent_status_label.visible = on_descent and _descent_trial_active
	if _descent_status_label.visible:
		_descent_status_label.text = "%.1f s" % maxf(_DESCENT_TRIAL_TIME_LIMIT - _descent_trial_elapsed, 0.0)
		_descent_status_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.32, 0.98))

func _on_final_boss_defeated() -> void:
	if _ending_sequence_started:
		return
	_ending_sequence_started = true
	GameManager.set_story_flag(_FINAL_BOSS_DEFEATED_FLAG, true)
	_final_boss_fight_active = false
	_set_final_boss_gate_locked(_FINAL_ENTRY_GATE_NAME, false)
	_set_final_boss_gate_locked(_FINAL_EXIT_GATE_NAME, false)
	_set_post_boss_savepoints_enabled(true)
	_set_exit_portal_unlocked(true)
	_set_final_ending_visuals_visible(true)
	await _play_final_ending_sequence()
	SaveSystem.save()
	NotificationManager.show_item_acquired("新雪道已开启", "沿王座右侧的雪道滑向山脚")

func _on_exit_portal_reached(body: Node) -> void:
	if _victory_cg_triggered or not body.is_in_group("player"):
		return
	if not GameManager.has_story_flag(_FINAL_BOSS_DEFEATED_FLAG):
		return
	_victory_cg_triggered = true
	SaveSystem.save()
	GameManager.complete_game()

func _set_post_boss_savepoints_enabled(is_enabled: bool) -> void:
	for savepoint in _post_boss_savepoints:
		if not is_instance_valid(savepoint):
			continue
		savepoint.set_deferred("monitoring", is_enabled)
		savepoint.set_deferred("monitorable", is_enabled)
		savepoint.modulate = Color(1.0, 1.0, 1.0, 1.0) if is_enabled else Color(0.55, 0.62, 0.86, 0.32)
		var shape := savepoint.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if shape != null:
			shape.set_deferred("disabled", not is_enabled)
		var label := savepoint.get_node_or_null("SavedLabel") as Label
		if label != null and not is_enabled:
			label.visible = false

func _ensure_final_boss_arena_layout() -> void:
	if has_node(_FINAL_ARENA_LAYOUT_NAME):
		return
	var arena := Node2D.new()
	arena.name = _FINAL_ARENA_LAYOUT_NAME
	add_child(arena)

	arena.add_child(_make_final_boss_gate(
		_FINAL_ENTRY_GATE_NAME,
		Vector2(2850.0, 80.0),
		Vector2(64.0, 520.0),
		true
	))
	arena.add_child(_make_final_boss_gate(
		_FINAL_EXIT_GATE_NAME,
		Vector2(4100.0, 180.0),
		Vector2(64.0, 900.0),
		false
	))
	_add_final_boss_trigger(arena)
	_add_final_boss_arena_runes(arena)

func _make_final_boss_gate(
	node_name: String,
	node_position: Vector2,
	size: Vector2,
	start_disabled: bool
) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = node_name
	body.position = node_position

	var collision := CollisionShape2D.new()
	collision.name = "Col"
	var shape := RectangleShape2D.new()
	shape.size = size
	collision.shape = shape
	collision.disabled = start_disabled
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
	visual.color = Color(0.72, 0.90, 1.0, 0.42)
	visual.visible = not start_disabled
	visual.z_index = 4
	body.add_child(visual)
	return body

func _add_final_boss_trigger(arena: Node) -> void:
	var trigger := Area2D.new()
	trigger.name = _FINAL_ARENA_TRIGGER_NAME
	trigger.position = Vector2(3000.0, 260.0)
	trigger.collision_layer = 0
	trigger.set_collision_mask_value(1, false)
	trigger.set_collision_mask_value(2, true)

	var collision := CollisionShape2D.new()
	collision.name = "CollisionShape2D"
	var shape := RectangleShape2D.new()
	shape.size = Vector2(180.0, 210.0)
	collision.shape = shape
	trigger.add_child(collision)
	trigger.body_entered.connect(_on_final_boss_trigger_body_entered)
	arena.add_child(trigger)

func _add_final_boss_arena_runes(arena: Node) -> void:
	var backdrop := Polygon2D.new()
	backdrop.name = "FinalBossArenaBackdrop"
	backdrop.polygon = PackedVector2Array([
		Vector2(2960.0, -90.0),
		Vector2(3940.0, -90.0),
		Vector2(3990.0, 350.0),
		Vector2(2920.0, 350.0),
	])
	backdrop.color = Color(0.035, 0.070, 0.135, 0.72)
	backdrop.z_index = -5
	arena.add_child(backdrop)

	var floor_glow := Line2D.new()
	floor_glow.name = "FinalArenaFloorSeal"
	floor_glow.points = PackedVector2Array([
		Vector2(3070.0, 324.0),
		Vector2(3260.0, 316.0),
		Vector2(3440.0, 324.0),
		Vector2(3640.0, 316.0),
		Vector2(3830.0, 324.0),
	])
	floor_glow.width = 5.0
	floor_glow.default_color = Color(0.62, 0.90, 1.0, 0.34)
	floor_glow.z_index = 1
	arena.add_child(floor_glow)

	var crown_line := Line2D.new()
	crown_line.name = "FinalArenaCrownSeal"
	crown_line.points = PackedVector2Array([
		Vector2(3060.0, 86.0),
		Vector2(3240.0, 18.0),
		Vector2(3440.0, 18.0),
		Vector2(3660.0, 78.0),
		Vector2(3860.0, 42.0),
	])
	crown_line.width = 7.0
	crown_line.default_color = Color(0.90, 0.98, 1.0, 0.34)
	crown_line.z_index = -1
	arena.add_child(crown_line)

	for marker in [
		["FinalArenaRuneA", Vector2(3160.0, 322.0)],
		["FinalArenaRuneB", Vector2(3400.0, 322.0)],
		["FinalArenaRuneC", Vector2(3760.0, 322.0)],
	]:
		var rune := Polygon2D.new()
		rune.name = String(marker[0])
		rune.position = marker[1]
		rune.polygon = PackedVector2Array([
			Vector2(0.0, -12.0),
			Vector2(12.0, 0.0),
			Vector2(0.0, 12.0),
			Vector2(-12.0, 0.0),
		])
		rune.color = Color(0.68, 0.92, 1.0, 0.34)
		rune.z_index = 2
		arena.add_child(rune)

func _ensure_final_ending_visuals() -> void:
	if has_node("GeneratedFinalEndingVisuals"):
		_final_ending_visuals = get_node("GeneratedFinalEndingVisuals") as Node2D
		return
	var visuals := Node2D.new()
	visuals.name = "GeneratedFinalEndingVisuals"
	visuals.z_index = -1
	visuals.visible = false
	add_child(visuals)
	_final_ending_visuals = visuals

	var dawn := Polygon2D.new()
	dawn.name = "DawnBeam"
	dawn.polygon = PackedVector2Array([
		Vector2(3390.0, -140.0),
		Vector2(3660.0, -140.0),
		Vector2(4360.0, 760.0),
		Vector2(4040.0, 760.0),
	])
	dawn.color = Color(1.0, 0.86, 0.42, 0.22)
	dawn.z_index = -3
	visuals.add_child(dawn)

	var crown := Line2D.new()
	crown.name = "BrokenCrownRoadmark"
	crown.points = PackedVector2Array([
		Vector2(3692.0, 286.0),
		Vector2(3712.0, 264.0),
		Vector2(3734.0, 288.0),
		Vector2(3755.0, 262.0),
		Vector2(3776.0, 288.0),
		Vector2(3800.0, 266.0),
		Vector2(3820.0, 290.0),
	])
	crown.width = 6.0
	crown.default_color = Color(1.0, 0.86, 0.42, 0.88)
	crown.z_index = 4
	visuals.add_child(crown)

	var road := Line2D.new()
	road.name = "NewRoadLight"
	road.points = PackedVector2Array([
		Vector2(3820.0, 318.0),
		Vector2(4080.0, 520.0),
		Vector2(4380.0, 760.0),
		Vector2(4620.0, 740.0),
		Vector2(4900.0, 400.0),
	])
	road.width = 5.0
	road.default_color = Color(1.0, 0.92, 0.52, 0.52)
	road.z_index = 3
	visuals.add_child(road)

func _set_final_ending_visuals_visible(is_visible: bool) -> void:
	if _final_ending_visuals != null:
		_final_ending_visuals.visible = is_visible

func _play_final_ending_sequence() -> void:
	await SceneManager.show_story_quote(_ENDING_QUOTES[0], _ENDING_QUOTE_DURATION)
	SoundManager.play_narrative_chime()
	await get_tree().create_timer(0.7).timeout
	SoundManager.play_narrative_chime()
	await SceneManager.show_story_quote(_ENDING_QUOTES[1], _ENDING_QUOTE_DURATION)

func _on_final_boss_trigger_body_entered(body: Node) -> void:
	if not body.is_in_group("player") or GameManager.has_story_flag(_FINAL_BOSS_DEFEATED_FLAG):
		return
	_lock_final_boss_arena()
	var trigger := _get_final_boss_trigger()
	if trigger != null:
		trigger.set_deferred("monitoring", false)
	_record_final_boss_identity()
	if not GameManager.has_story_flag(_FINAL_BOSS_INTRO_SEEN_FLAG):
		GameManager.set_story_flag(_FINAL_BOSS_INTRO_SEEN_FLAG, true)
		if is_instance_valid(_snow_king) and _snow_king.has_method("play_narrative_intro_pose"):
			await _snow_king.play_narrative_intro_pose()
		await SceneManager.show_story_quote(_FINAL_BOSS_INTRO_QUOTE, 6.2)

func _record_final_boss_identity() -> void:
	StoryLogManager.record_entry(
		_FINAL_BOSS_IDENTITY_ENTRY_ID,
		"最后一扇门：初代守山者",
		"所谓雪山之王，是雪痕骑士团第一位守山者。他以王冠与肉身压住白夜之核最后的裂口，王名只是漫长职责留下的误称。",
		"断冠王座",
		"最终真相"
	)

func _update_final_boss_containment() -> void:
	if GameManager.has_story_flag(_FINAL_BOSS_DEFEATED_FLAG):
		return
	if not is_instance_valid(_snow_king):
		return
	if _final_boss_fight_active:
		_set_final_boss_gate_locked(_FINAL_ENTRY_GATE_NAME, true)
		_set_final_boss_gate_locked(_FINAL_EXIT_GATE_NAME, true)
		_set_post_boss_savepoints_enabled(false)
		_set_exit_portal_unlocked(false)
		return
	var px := _player.global_position.x
	if px >= _FINAL_ARENA_LOCK_START_X and px <= _FINAL_ARENA_LOCK_END_X:
		_lock_final_boss_arena()

func _lock_final_boss_arena() -> void:
	if GameManager.has_story_flag(_FINAL_BOSS_DEFEATED_FLAG):
		return
	_final_boss_fight_active = true
	_set_final_boss_gate_locked(_FINAL_ENTRY_GATE_NAME, true)
	_set_final_boss_gate_locked(_FINAL_EXIT_GATE_NAME, true)
	_set_post_boss_savepoints_enabled(false)
	_set_exit_portal_unlocked(false)

func _set_final_boss_gate_locked(gate_name: String, is_locked: bool) -> void:
	var gate := get_node_or_null("%s/%s" % [_FINAL_ARENA_LAYOUT_NAME, gate_name]) as StaticBody2D
	if gate == null:
		return
	var shape := gate.get_node_or_null("Col") as CollisionShape2D
	if shape != null:
		shape.set_deferred("disabled", not is_locked)
	var visual := gate.get_node_or_null("Visual") as Polygon2D
	if visual != null:
		visual.visible = is_locked

func _get_final_boss_trigger() -> Area2D:
	return get_node_or_null("%s/%s" % [_FINAL_ARENA_LAYOUT_NAME, _FINAL_ARENA_TRIGGER_NAME]) as Area2D

func _set_exit_portal_unlocked(is_unlocked: bool) -> void:
	if not is_instance_valid(_exit_portal):
		return
	_exit_portal.set_deferred("monitoring", is_unlocked)
	_exit_portal.set_deferred("monitorable", is_unlocked)
	if is_instance_valid(_exit_portal_collision):
		_exit_portal_collision.set_deferred("disabled", not is_unlocked)
	_exit_portal.modulate = Color(1.0, 1.0, 1.0, 1.0) if is_unlocked else Color(0.55, 0.62, 0.86, 0.42)
	if is_instance_valid(_exit_portal_label):
		_exit_portal_label.text = "► 抵达山脚" if is_unlocked else "击败雪山之王后开启"
	if is_unlocked and _exit_portal.has_method("refresh_requirement_display"):
		_exit_portal.call_deferred("refresh_requirement_display")
