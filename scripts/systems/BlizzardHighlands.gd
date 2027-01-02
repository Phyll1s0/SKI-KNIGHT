extends "res://scripts/systems/BaseMap.gd"
# Houses and lee pockets protect against the same wind that drives the skier.

const WindBook := preload("res://scripts/systems/BellChronicle.gd")
const _MAP_VISUAL_HELPER := preload("res://scripts/systems/MapVisualHelper.gd")
const _BLIZZARD_SURFACE_TEXTURE := "res://assets/generated/terrain/blizzard_hardpack_surface.png"
const _BLIZZARD_FOREGROUND_TEXTURE := "res://assets/generated/foregrounds/blizzard_flag_foreground.png"
const _BOSS2_DEFEATED_FLAG := "boss2_defeated"
const _BOSS2_INTRO_SEEN_FLAG := "boss2_intro_seen"
const _BOSS2_INTRO_QUOTE := "冰杖上刻着：风门巫师，赫尔岑。\n「别站风口。上一个不听的，围巾至今还挂在塔尖。」"
const _BOSS2_IDENTITY_ENTRY_ID := "boss_identity_second_lock"
const _WIND_CYCLE_DURATION := 6.0
const _TAILWIND_WINDOW_DURATION := 2.0
const _LAKE_DRIVE := ["highland_wind_vane_calibrated", "highland_lake_gauge_raised"]
const _TAILWIND_TRIAL_FLAG := "blizzard_tailwind_trial_complete"
const _TAILWIND_TRIAL_START_X := 1180.0
const _TAILWIND_TRIAL_FINISH_X := 1880.0
const _TAILWIND_TRIAL_MAX_Y := 660.0
const _SHELTER_ZONES: Array[Dictionary] = [
	{"name": "被埋哨塔", "rect": Rect2(740, 330, 430, 620)},
	{"name": "山脊残墙", "rect": Rect2(1610, 690, 330, 250)},
	{"name": "背风岩檐", "rect": Rect2(1610, 388, 245, 214)},
	{"name": "风廊营地", "rect": Rect2(2910, 730, 350, 250)},
	{"name": "风门前庭", "rect": Rect2(2910, 120, 370, 250)},
	{"name": "旧风帆绳场", "rect": Rect2(4616, 743, 208, 186)},
	{"name": "绳场后门", "rect": Rect2(6386, 823, 208, 185)},
	{"name": "湖畔救生棚", "rect": Rect2(5250, 740, 420, 300)},
	{"name": "雪尺水房", "rect": Rect2(6860, 260, 1190, 800)},
	{"name": "背风湖岸", "rect": Rect2(8050, 565, 1950, 635)},
	{"name": "断尺岩檐", "rect": Rect2(8220, 295, 224, 192)},
	{"name": "折风岬", "rect": Rect2(9060, 308, 302, 166)},
]

# 强风参数
@export var wind_force: float = 88.0       # 水平风力（像素/秒²）
@export var wind_direction: float = 1.0    # 1.0=向右, -1.0=向左
@export var wind_gust_interval: float = _WIND_CYCLE_DURATION

var _wind_timer: float = 0.0
var _tailwind_active: bool = true
var _tailwind_trial_active: bool = false
var _wind_vane: Control
@onready var _storm := preload("res://scripts/effects/RidgeStorm.gd").new()


@onready var _boss2: Node2D = $FrozenGuardBoss
@onready var _portal_to_ice_cave: Area2D = $PortalToIceCave
@onready var _portal_to_ice_cave_collision: CollisionShape2D = $PortalToIceCave/CollisionShape2D

# BaseMap 已处理 cold_zone 扣血，cold_zone = true 在场景导出属性里设置

func _enter_tree() -> void:
	# Once the east shelf becomes a boarding platform, guard the western
	# approach to the survey scale. Set the patrol origin before enemy ready.
	if GameManager.has_story_flag("wind_abbey_passed"):
		$SurveyLake/DriftCaliper.position = Vector2(8052, 470)


func _ready() -> void:
	migrate_removed_rest_respawn(
		[Vector2(1760.0, 840.0), Vector2(3040.0, 840.0)],
		["SavePoint1", "SavePointBossApproach"]
	)
	_upgrade_map_readability()
	super._ready()
	# The old runout ended beyond the wind. Seat the skier under the grate,
	# but leave the jump and the decision to catch the draft to the player.
	var shoe := preload("res://scripts/patrol/PostBuffer.gd").new()
	var bed: PackedVector2Array = $SurveyLake/FloorLake/Col.polygon.slice(0,-2)
	const Wake := preload("res://scripts/patrol/TrailWake.gd")
	const Patch := preload("res://scripts/patrol/SnowPatch.gd")
	# The shaded descent freezes, not the shore where the supply and
	# well stand. A basic skier gets 380 px to brake before the medicine.
	Patch.place($SurveyLake, _player, bed, 5045, 426, Patch.ICE).z_index = -1
	# The exposed bank starts past the sail passage and ends before the
	# lift. A first short crossing precedes the longer faces in the spillway.
	Patch.place($SurveyLake, _player, bed, 6985, 270, Patch.SCREE).z_index = -1
	Wake.fit($SurveyLake, _player, bed, 5926, Wake.SAIL)
	Wake.fit($SurveyLake, _player, bed, 6160, Wake.SPRING, 1.0, false)
	var ledge := $SurveyLake/KiteRock
	var crest: PackedVector2Array = ledge.transform * ledge.profile
	Wake.fit($SurveyLake, _player, crest, 8750, Wake.SPRING, -1.0, false).mark_takeoff()
	shoe.mount($SurveyLake, _player, bed, $SurveyLake/EastDraft.position.x - 36.0, 1.0, "", true)
	$StormCorridorUpdraft.mark_launch(Vector2(3015, 860))
	_setup_highland_rooms()
	add_child(preload("res://scripts/systems/HighlandGuide.gd").new())
	const Traces := preload("res://scripts/systems/EarlyTracks.gd")
	Traces.install(self, Traces.Pass.SADDLE)
	preload("res://scripts/patrol/WindTrain.gd").highland(self, _player)
	_setup_noncombat_interaction()
	GameManager.story_flag_changed.connect(_lake_drive_changed)
	_sync_lake_draft()
	_ensure_wind_status_ui()
	_storm.spindrift = $GeneratedHighlandWorld/BlizzardFlagForegroundSet/RegionParticles
	add_child(_storm)
	# Replace the generic screen snowfall, even when the HUD changes rooms.
	$HUD.use_ambient_snow = false
	$HUD/SnowParticles.hide()
	preload("res://scripts/systems/AlpineExposure.gd").install(self)
	_configure_boss2_flow()
	preload("res://scripts/systems/PassWatch.gd").fit(self, $PortalToIceCave.position + Vector2(-47, 2), _BOSS2_DEFEATED_FLAG)
	wind_direction = -1.0
	_update_wind_status_ui()

func _lake_drive_changed(key: String, _on: bool) -> void:
	if key in _LAKE_DRIVE:
		_sync_lake_draft.call_deferred()

func _sync_lake_draft() -> void:
	var existing := $SurveyLake.get_node_or_null("GaugeDraft")
	if not _LAKE_DRIVE.all(GameManager.has_story_flag):
		if existing:
			$SurveyLake.remove_child(existing)
			existing.queue_free()
			$HUD/Minimap.refresh()
		return
	if existing:
		return
	# The pennant sits on the lip, east of the rest stop. The air only
	# catches a jump: skiers passing beneath the arch stay on the lake.
	var jet := preload("res://scenes/systems/WindColumn.tscn").instantiate()
	jet.name = "GaugeDraft"
	jet.position = Vector2(7900, 637)
	jet.column_size = Vector2(198, 318)
	jet.lift_speed = -440.0
	jet.jump_entry = true
	jet.landing_drift = 146.0
	$SurveyLake.add_child(jet)
	jet.mark_launch(Vector2(7825, 811))
	$HUD/Minimap.refresh()

func _setup_noncombat_interaction() -> void:
	ensure_world_interaction({
		"name": "RaiseLakeGauge", "id": "highland_lake_gauge_raised",
		"position": Vector2(7520, 784), "display_name": "水房起绳机",
		"prompt": "收绳", "style": 4,
		"completion": "浮标贴上了红线。",
	})
	ensure_world_interaction({
		"name": "CalibrateWatchtowerWindVane",
		"id": "highland_wind_vane_calibrated",
		"position": Vector2(1080, 811),
		"display_name": "哨塔风向标",
		"prompt": "校准风向标，延长顺风",
		"completion": "红帆鼓起来了。",
		"style": 2,
		"gold": 24,
	})

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _active_map_room_id == "wind_chapel" or _active_map_room_id.begins_with("rescue_"):
		_tailwind_trial_active = false
		_wind_vane.hide()
		_storm.advance(delta, 0.0, 0.0, true)
		return
	_update_wind(delta)
	_apply_wind(delta)
	_update_tailwind_trial()
	_update_wind_status_ui()

func get_rest_pacing_plan() -> Array[Dictionary]:
	return [
		{"from": "SavePoint1", "to": "SavePointBossApproach", "target_seconds": 125.0},
		{"from": "SavePointBossApproach", "to": "LakeRest", "target_seconds": 135.0},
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
	if at.y < 0 or at.x < 890 or not _shelter_at(at).is_empty(): return false
	# The high forge and the flag lodge are roofed even when the lake is exposed.
	if at.x >= 2740 and at.x <= 3790: return false
	return at.x < 9250

func _apply_wind(delta: float) -> void:
	if not is_instance_valid(_player):
		return
	if _wind_sheltered():
		_storm.advance(delta, 0.0, 0.0, false)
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
	var applied_direction := _applied_wind_direction(input_dir)
	var force_multiplier := 0.82 if _tailwind_active else 1.0
	_storm.advance(delta, applied_direction, zone_mult * force_multiplier, false)
	var resistance: float = 0.4 if input_dir * applied_direction < 0 else 1.0
	_player.velocity.x += wind_force * applied_direction * resistance * zone_mult * force_multiplier * delta

func _wind_sheltered() -> bool:
	return not _get_active_shelter_name().is_empty() or $RunMouth.can_focus()

func weather_trim_db() -> float:
	return lerpf(-12.0, 1.0, _storm.strength)

func _applied_wind_direction(input_dir: float) -> float:
	if not _tailwind_active:
		return wind_direction
	if not is_zero_approx(input_dir):
		return signf(input_dir)
	if is_instance_valid(_player) and absf(_player.velocity.x) > 30.0:
		return signf(_player.velocity.x)
	return 1.0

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
	_add_wind_shelter_visuals()

func _add_highland_mountain_world() -> void:
	if has_node("GeneratedHighlandWorld"):
		return
	var world := Node2D.new()
	world.name = "GeneratedHighlandWorld"
	world.z_index = -16
	add_child(world)
	_MAP_VISUAL_HELPER.add_region_foreground_set(
		world,
		"BlizzardFlagForegroundSet",
		_BLIZZARD_FOREGROUND_TEXTURE,
		[
			{"position": Vector2(920, 580), "scale": 0.43, "z_index": -2},
			{"position": Vector2(1980, 716), "scale": 0.34, "flip_h": true, "z_index": -2},
			{"position": Vector2(3100, 560), "scale": 0.40, "z_index": -2},
		],
		2,
		Rect2(-850, -480, 1700, 960),
		Color(0.86, 0.96, 1.0, 0.38)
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
	var structures := preload("res://scripts/systems/AlpineStructures.gd")
	landmarks.name = "GeneratedHighlandRouteLandmarks"
	landmarks.z_index = -2
	add_child(landmarks)
	structures.place(landmarks, "WestLanding", structures.TRESTLE,
			Vector2(581, 784), Vector2(83, 319), Color("#a6bbcf"), -2)
	structures.place(landmarks, "CrestSilk", structures.PENNANT,
			Vector2(992, 407), Vector2(60, 82))

	for arch in [
		["WindGateLowerArch", Vector2(590, 860), 164.0, 146.0],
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
		["FinalSafeCairn", Vector2(3200, 830)],
	]:
		_MAP_VISUAL_HELPER.add_small_cairn(
			landmarks,
			String(cairn[0]),
			cairn[1],
			Color(0.62, 0.72, 0.82, 0.90),
			1
		)

func _configure_boss2_flow() -> void:
	if GameManager.has_story_flag(_BOSS2_DEFEATED_FLAG):
		if is_instance_valid(_boss2):
			_boss2.queue_free()
		_set_ice_cave_portal_unlocked(true)
		return
	preload("res://scripts/systems/KeeperChamber.gd").watch_entry(self, _enter_chapel)
	_set_ice_cave_portal_unlocked(false)
	if is_instance_valid(_boss2) and _boss2.has_signal("defeated"):
		_boss2.defeated.connect(_on_boss2_defeated, CONNECT_ONE_SHOT)

func _enter_chapel() -> void:
	_record_boss2_identity()
	if not GameManager.has_story_flag(_BOSS2_INTRO_SEEN_FLAG):
		GameManager.set_story_flag(_BOSS2_INTRO_SEEN_FLAG, true)
		$HUD.show_echo("风门巫师 · 逆风执杖", "赫尔岑")
		if is_instance_valid(_boss2) and _boss2.has_method("play_narrative_intro_pose"):
			_boss2.play_narrative_intro_pose()

func _record_boss2_identity() -> void:
	StoryLogManager.record_entry(
		_BOSS2_IDENTITY_ENTRY_ID,
		"风口里的赫尔岑",
		WindBook.WIND_SIGHT + "\n\n" + _BOSS2_INTRO_QUOTE,
		"风眼礼堂",
		"守锁者身份"
	)

func _on_boss2_defeated() -> void:
	GameManager.set_story_flag(_BOSS2_DEFEATED_FLAG, true)
	_set_ice_cave_portal_unlocked(true)
	var echo := WindBook.WIND_REST
	if StoryLogManager.is_read("woven_shelter"):
		echo = "他用冰杖挑开门帘，露出铁梯，捻起我袖上的红线：「门帘添了绒？这下能摘手套了。」"
	var ending := echo + "\n「你师父？往下走了。她嫌这儿漏风。」"
	StoryLogManager.add_postscript(_BOSS2_IDENTITY_ENTRY_ID, ending)
	$HUD.keeper_farewell(echo, "赫尔岑")
	SaveSystem.save()

func _set_ice_cave_portal_unlocked(is_unlocked: bool) -> void:
	if not is_instance_valid(_portal_to_ice_cave):
		return
	_portal_to_ice_cave.set_deferred("monitoring", is_unlocked)
	_portal_to_ice_cave.set_deferred("monitorable", is_unlocked)
	if is_instance_valid(_portal_to_ice_cave_collision):
		_portal_to_ice_cave_collision.set_deferred("disabled", not is_unlocked)
	_portal_to_ice_cave.get_node("TrailProp").set_barred(not is_unlocked)
	if is_unlocked and _portal_to_ice_cave.has_method("refresh_requirement_display"):
		_portal_to_ice_cave.call_deferred("refresh_requirement_display")

func _setup_highland_rooms() -> void:
	var draft := make_room_exit("station_to_spur", Vector2(7900, 796), "up", "wind_spur", "shortcut")
	draft.required_flags = _LAKE_DRIVE
	draft.concealed_valve = true
	var definitions: Array[Dictionary] = [
		{
			"id": "buried_watchtower",
			"name": "被埋哨塔",
			"landmark": "半埋塔楼、营火与冰刃藏室",
			"challenge_flag": "hidden_cache_watchtower",
			"rect": Rect2(0, -180, 1000, 1340),
			"camera": Rect2(0, -180, 1500, 1180),
			"exits": [
				make_room_exit("watchtower_to_glacier", Vector2(40, 840), "left", "glacier_maze", "portal"),
				make_room_exit("watchtower_to_crosswind", Vector2(1000, 840), "right", "crosswind_corridor", "main"),
				make_room_exit("watchtower_to_frontcourt", $WatchtowerShortcutReturn.position, "right", "wind_column_rift", "shortcut", "", "watchtower_frontcourt_shortcut").merged({"passage_peer": $FrontcourtShortcutSeal.position}),
			],
		},
		{
			"id": "crosswind_corridor",
			"name": "横风长廊",
			"landmark": "残墙避风处与换向风向标",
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
			"landmark": "三段风柱与封冰的检修道",
			"challenge_flag": "watchtower_frontcourt_shortcut",
			"rect": Rect2(1900, -180, 1000, 1340),
			"camera": Rect2(1500, -180, 1800, 1340),
			"exits": [
				make_room_exit("rift_to_crosswind", Vector2(1900, 840), "left", "crosswind_corridor", "main"),
				make_room_exit("antechamber_shortcut", $FrontcourtShortcutSeal.position, "left", "buried_watchtower", "shortcut", "冰刃", "watchtower_frontcourt_shortcut").merged({"passage_peer": $WatchtowerShortcutReturn.position}),
				make_room_exit("rift_to_antechamber", Vector2(2900, 840), "right", "guard_antechamber", "main"),
				make_room_exit("rift_to_gate_high", Vector2(2900, 360), "right", "second_lock_wind_gate", "branch"),
			],
		},
		{
			"id": "guard_antechamber",
			"name": "风门前庭",
			"landmark": "背风营地与匠棚",
			"rect": Rect2(2900, 360, 900, 800),
			"camera": Rect2(2350, 120, 2040, 1040),
			"exits": [
				make_room_exit("antechamber_to_rift", Vector2(2900, 840), "left", "wind_column_rift", "main"),
				make_room_exit("antechamber_to_gate", Vector2(3040, 360), "up", "second_lock_wind_gate", "branch"),
				make_room_exit("antechamber_to_lake", Vector2(3800, 732), "right", "lake_inlet", "main"),
			],
		},
		{
			"id": "second_lock_wind_gate",
			"name": "第二锁风门",
			"landmark": "风门神龛与回程暗梯",
			"challenge_flag": _BOSS2_DEFEATED_FLAG,
			"rect": Rect2(2900, -180, 1140, 540),
			"camera": Rect2(2350, -180, 2250, 1050),
			"exits": [
				make_room_exit("gate_to_rift", Vector2(2900, 360), "left", "wind_column_rift", "branch"),
				make_room_exit("gate_to_antechamber", Vector2(3040, 360), "down", "guard_antechamber", "branch"),
				make_room_exit("gate_to_inlet", Vector2(4010, 280), "right", "lake_inlet", "main"),
				make_room_exit("gate_to_cave", Vector2(3740, 240), "right", "ice_cave", "portal","",_BOSS2_DEFEATED_FLAG),
			],
		},
	]
	definitions.append_array([
		{"id":"lake_inlet", "name":"溢洪堤", "landmark":"放绳旗、堤背雪坡与西岸标尺",
		 "rect":Rect2(3800,-180,1000,1380), "camera":Rect2(3280,-100,2050,1300),
		 "exits":[make_room_exit("inlet_to_crest",Vector2(4020,291),"left","second_lock_wind_gate","branch"),
			make_room_exit("inlet_to_guard",Vector2(3800,732),"left","guard_antechamber","branch"),
			make_room_exit("inlet_to_basin",Vector2(4800,862),"right","gauge_basin","main")]},
		{"id":"gauge_basin", "name":"测雪湖盆", "landmark":"三跨高栈、冻湖水尺与湖畔救生棚",
		 "rect":Rect2(4800,595,2240,605), "camera":Rect2(4260,140,3330,1060),
		 "exits":[make_room_exit("basin_to_inlet",Vector2(4800,862),"left","lake_inlet","main"),
			make_room_exit("basin_to_station",Vector2(7040,881),"right","gauge_station","main")]},
		{"id":"gauge_traverse", "name":"北岸标尺廊", "landmark":"凌空测量栈桥与巡山人手簿", "challenge_flag":"highland_survey_fieldbook",
		 "rect":Rect2(4800,-180,2240,775), "camera":Rect2(4260,-180,3330,1180),
		 "exits":[make_room_exit("gallery_drop_west",Vector2(4800,563),"left","lake_inlet","branch"),
			make_room_exit("gallery_to_lift",Vector2(7010,448),"down","gauge_station","shortcut","","highland_lake_gauge_raised")]},
		{"id":"gauge_station", "name":"雪尺水房", "landmark":"暖窗水房、起绳机与湖面浮标", "challenge_flag":"highland_lake_gauge_raised",
		 "rect":Rect2(7040,-180,1060,1380), "camera":Rect2(6630,-160,3370,1360),
		 "exits":[make_room_exit("station_to_basin",Vector2(7040,881),"left","gauge_basin","main"),
			make_room_exit("station_to_gallery",Vector2(7430,790),"up","gauge_traverse","shortcut","","highland_lake_gauge_raised"),
			draft,
			make_room_exit("station_to_lee",Vector2(8100,758),"right","east_lee","main")]},
		{"id":"east_lee", "name":"背风湖岸", "landmark":"岩拱下的水尺和倒卷的风旗",
		 "rect":Rect2(8100,565,1900,635), "camera":Rect2(6630,-160,3370,1360),
		 "exits":[make_room_exit("lee_to_station",Vector2(8100,758),"left","gauge_station","branch"),
			make_room_exit("lee_to_spur",Vector2(9730,889),"up","wind_spur","main")]},
		{"id":"wind_spur", "name":"折风岬", "landmark":"两道风蚀岩梁与折断的水尺", "challenge_flag":"highland_wind_trace",
		 "rect":Rect2(8100,-180,1900,745), "camera":Rect2(6630,-160,3370,1360),
		 "exits":[make_room_exit("spur_to_lee",Vector2(8650,463),"down","east_lee","branch"),
			make_room_exit("spur_to_station",Vector2(8100,486),"left","gauge_station","branch")]},
	])
	preload("res://scripts/systems/FlagRun.gd").install(self,definitions,false)
	preload("res://scripts/systems/KeeperChamber.gd").install(self,definitions,"BlizzardHighlands")
	preload("res://scripts/systems/SpillwaySails.gd").new().build(self,definitions)
	setup_map_rooms(definitions)

func blocks_turret_sight(at: Vector2) -> bool:
	return not _shelter_at(at).is_empty()

func _get_active_shelter_name() -> String:
	return _shelter_at(_player.global_position) if is_instance_valid(_player) else ""

func _shelter_at(at: Vector2) -> String:
	for shelter in _SHELTER_ZONES:
		var shelter_rect: Rect2 = shelter["rect"]
		if shelter_rect.has_point(at):
			return String(shelter["name"])
	return ""

func _ensure_wind_status_ui() -> void:
	_wind_vane = Control.new()
	_wind_vane.name = "WindDial"
	$HUD/TrailGauge.add_child(_wind_vane)
	_wind_vane.position = Vector2(315,24)
	_wind_vane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wind_vane.draw.connect(_draw_wind_vane)

func _update_wind_status_ui() -> void:
	_wind_vane.visible = not _wind_sheltered()
	_wind_vane.queue_redraw()

func _draw_wind_vane() -> void:
	const PINS := preload("res://assets/generated/foregrounds/oath_brooches.webp")
	var direction := _applied_wind_direction(Input.get_axis("move_left", "move_right"))
	var ink := Color("#fed17b") if _tailwind_active else Color("#92d5e2")
	var duration := _tailwind_duration() if _tailwind_active else _WIND_CYCLE_DURATION - _tailwind_duration()
	var elapsed := _wind_timer if _tailwind_active else _wind_timer - _tailwind_duration()
	var remaining := clampf(1.0 - elapsed / duration, 0, 1)
	_wind_vane.draw_circle(Vector2.ZERO, 22, Color("#102131"), true, -1, true)
	_wind_vane.draw_arc(Vector2.ZERO, 20, -PI/2, TAU * remaining - PI/2, 48, ink, 2.5, true)
	var tip := Vector2(21 * direction, 0)
	_wind_vane.draw_colored_polygon(PackedVector2Array([tip + Vector2.UP * 4,
		tip + Vector2(6 * direction, 0), tip + Vector2.DOWN * 4]), ink)
	if is_instance_valid(_player) and _is_cold_exposed(_player.position) and not EquipmentManager.is_cold_proof():
		for side: float in [-1.0,0.0,1.0]:
			var arm := Vector2(0,6).rotated(side*PI/3)
			_wind_vane.draw_line(Vector2(0,30)-arm,Vector2(0,30)+arm,Color("#ceefff"),2,true)
	var angle := PI * 0.25 - 0.14 + 0.075 * sin(_wind_timer * 7.0)
	_wind_vane.draw_set_transform(Vector2.ZERO, direction * angle, Vector2(direction, 1))
	var cell := PINS.get_size() / 3.0
	_wind_vane.draw_texture_rect_region(PINS, Rect2(-15,-15,30,30), Rect2(cell.x,0,cell.x,cell.y), ink)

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
	play_chime: bool = true
) -> bool:
	if GameManager.has_story_flag(_TAILWIND_TRIAL_FLAG):
		return false
	GameManager.set_story_flag(_TAILWIND_TRIAL_FLAG, true)
	GameManager.add_gold(40)
	GameManager.gain_exp(80)
	if play_chime:
		SoundManager.play_narrative_chime()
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
		["GaugeShelterArch", Vector2(8330, 458), 270.0, 194.0],
		["RidgeShelterArch", Vector2(1760, 880), 238.0, 132.0],
		["AntechamberShelterArch", Vector2(2990, 293), 184.0, 136.0],
	]:
		_MAP_VISUAL_HELPER.add_route_arch(
			shelters,
			String(shelter[0]),
			shelter[1],
			float(shelter[2]),
			float(shelter[3]),
			Color(0.28, 0.43, 0.56, 0.78),
			-3
		)
