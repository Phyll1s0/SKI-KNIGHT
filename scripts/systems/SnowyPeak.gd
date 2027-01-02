extends "res://scripts/systems/BaseMap.gd"
# 雪山顶峰 — 逆风攀顶 + Boss后飞速下山
# Zone1-3 (x<DESCENT_X): 强双向极风，玩家逆势爬升
# Zone4  (x>=DESCENT_X): 微风顺向助推，配合下坡形成爽快冲刺感

const _MAP_VISUAL_HELPER := preload("res://scripts/systems/MapVisualHelper.gd")
const _WIND_COLUMN_SCENE := preload("res://scenes/systems/WindColumn.tscn")
const _SUMMIT_SURFACE_TEXTURE := "res://assets/generated/terrain/summit_dawn_surface.png"
const Slate := preload("res://scripts/systems/WindwardSlate.gd")
const Fields := preload("res://scripts/systems/UpperSnowfields.gd")
const Patch := Fields.Patch
const _MAP_WIDTH := 8000.0

@export var peak_wind_force: float = 160.0    # Zone1-3 极风
@export var descent_wind_force: float = 30.0  # Zone4 顺风下山
const DESCENT_START_X: float = 4100.0
const _PEAK_WIND_END_X := 2400.0
const _FINAL_BOSS_DEFEATED_FLAG := "final_boss_defeated"
const _FINAL_BOSS_INTRO_SEEN_FLAG := "final_boss_intro_seen"
const Book := preload("res://scripts/systems/BellChronicle.gd")
const Fate := preload("res://scripts/systems/SummitFate.gd")
const Duel := preload("res://scripts/systems/SummitDuel.gd")
var _duel: Duel
const _FINAL_BOSS_IDENTITY_ENTRY_ID := "snow_king_last_gate_identity"
const _FINAL_ARENA_LAYOUT_NAME := "GeneratedFinalBossArenaLayout"
const _FINAL_ENTRY_GATE_NAME := "FinalBossEntryGate"
const _FINAL_EXIT_GATE_NAME := "FinalBossExitGate"
const _FINAL_ARENA_TRIGGER_NAME := "FinalBossArenaTrigger"
const _DESCENT_TRIAL_FLAG := "summit_high_snow_line_complete"
const FLAG_WALK := [
	# Level the wind lip so the first landing can be checked before the gap.
	[Vector2(5090,326), Vector2(5325,308), Vector2(5590,326), Vector2(5735,326)],
	# The lift slides into a level berth shared with the last 200 px of the bridge.
	[Vector2(5850,358), Vector2(5908,366), Vector2(6000,392), Vector2(6050,401), Vector2(6250,401)],
]
const _DESCENT_TRIAL_START_X := 4140.0
const _DESCENT_TRIAL_START_WINDOW_END_X := 4420.0
const _DESCENT_TRIAL_FINISH_X := 7600.0
const _DESCENT_TRIAL_TIME_LIMIT := 15.0
const _DESCENT_TRIAL_MIN_START_SPEED := 300.0
const _ENDING_QUOTES: Array[String] = [
	Book.CROWN_CRACK,
	"我收住板。山下传来两声铃，第二声稍微抢了一点。\n" + Book.CROWN_SOUP,
]

var _wind_dir: float = 1.0
var _wind_timer: float = 0.0
var _final_boss_fight_active: bool = false
var _ending_sequence_started: bool = false
var _victory_cg_triggered: bool = false
var _final_ending_visuals: Node2D = null
var _descent_trial_active := false
var _descent_trial_elapsed := 0.0
const Pennant := preload("res://scripts/systems/CoursePennant.gd")
var _takeoffs: Array[Pennant] = []
var _first_shelf_crossed := false
var _second_shelf_crossed := false
var _descent_status_label: Label = null

@onready var _snow_king: Node2D = $SnowKingBoss
@onready var _post_boss_savepoints: Array[Area2D] = []
@onready var _exit_portal: Area2D = $PortalExit
@onready var _exit_portal_collision: CollisionShape2D = $PortalExit/CollisionShape2D

func _ready() -> void:
	migrate_removed_rest_respawn([Vector2(2500,548)],["SavePoint3"],62)
	_upgrade_peak_readability()
	super._ready()
	_setup_peak_rooms()
	_setup_noncombat_interaction()
	const Line := preload("res://scripts/effects/HoistWire.gd")
	Line.new().connect_summit(self, $CrestCableWinch)
	Line.new().connect_summit(self, $StartDescentCableWinch, $CableCar1)
	_ensure_final_boss_arena_layout()
	_ensure_descent_route_options()
	preload("res://scripts/systems/AlpineExposure.gd").install(self)
	_lay_peak_snow()
	_ensure_descent_status_ui()
	_ensure_final_ending_visuals()
	_configure_final_boss_flow()
	if not _exit_portal.body_entered.is_connected(_on_exit_portal_reached):
		_exit_portal.body_entered.connect(_on_exit_portal_reached)

func _setup_noncombat_interaction() -> void:
	var station := {
		"id": "summit_cable_winch_started",
		"display_name": "新雪道缆车总闸",
		"prompt": "合闸",
		"completion": "谷底的两条缆索重新绷紧了。",
		"style": 4,
	}
	ensure_world_interaction(station.merged({
		"name": "StartDescentCableWinch", "position": Vector2(3650, 302),
	}))
	# Either lever closes the same circuit. The lower one is behind the king.
	const Course := preload("res://scripts/systems/FlagRun.gd")
	var lever := ensure_world_interaction(station.merged({
		"name": "CrestCableWinch", "position": Course.CROWN_BELL - Vector2(415, 18),
	}))
	lever.z_index = 2
	lever.interaction_radius = 82.0

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _active_map_room_id == "crown_sanctum" or _active_map_room_id.begins_with("rescue_"):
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
		# The stone threshold is in the lee; a rider can stop and re-enter.
		if not $RunMouth.can_focus() and not _in_watch_door(_player.global_position):
			_player.velocity.x += peak_wind_force * _wind_dir * resistance * delta
	elif px >= DESCENT_START_X and not _victory_cg_triggered:
		# Zone4: 微风向右，助力下山（不对抗）
		_player.velocity.x += descent_wind_force * delta
	_update_descent_trial(delta)
	_update_descent_status_ui()

func _in_watch_door(at: Vector2) -> bool:
	var door := get_node_or_null("RescuePassage/Shutter") as Node2D
	if not door: return false
	var gap := at - door.global_position
	return absf(gap.x) < 94 and absf(gap.y) <= 85


func _is_cold_exposed(at: Vector2) -> bool:
	return at.y >= 0 and at.y < 580.0 and at.x > 800.0 and at.x < _PEAK_WIND_END_X \
			and not GameManager.has_story_flag(_FINAL_BOSS_DEFEATED_FLAG) and not _in_watch_door(at)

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

func _add_peak_macro_world() -> void:
	if has_node("GeneratedPeakWorld"):
		return
	var world := Node2D.new()
	world.name = "GeneratedPeakWorld"
	add_child(world)
	var approach: PackedVector2Array = $SummitSpine/Profile.polygon.slice(0, -2)
	var return_run: PackedVector2Array = $HomewardRun/Profile.polygon.slice(0, -2)
	Slate.bed(world, approach, 210, Slate.STRATA, 188)
	Slate.bed(world, approach, 724, Slate.NEEDLE, 145, true)
	Slate.bed(world, approach, 1050, Slate.STRATA, 235)
	Slate.bed(world, approach, 1570, Slate.RUIN, 199)
	Slate.bed(world, approach, 2362, Slate.NEEDLE, 178)
	Slate.bed(world, return_run, 3175, Slate.STRATA, 342, true)
	Slate.bed(world, return_run, 3582, Slate.RUIN, 172)
	Slate.bed(world, return_run, 3790, Slate.STRATA, 181)
	Slate.bed(world, return_run, 4815, Slate.PINE, 226)
	Slate.bed(world, return_run, 5660, Slate.NEEDLE, 134)
	Slate.bed(world, return_run, 6315, Slate.STRATA, 185)
	Slate.bed(world, return_run, 6920, Slate.PINE, 216, true)
	# Only the real broken crown appears, at the post-duel inscription.
	var flurries := Node2D.new()
	flurries.name = "SummitCrownForegroundSet"
	flurries.z_index = -9
	world.add_child(flurries)
	_MAP_VISUAL_HELPER.add_region_particles(flurries, 4,
		Rect2(0, 40, _MAP_WIDTH, 900), Color(1.0, 0.88, 0.61, 0.32))
	_MAP_VISUAL_HELPER.add_wind_streaks(world, "PeakJetstream", _MAP_WIDTH, 70.0, 960.0,
		34, Vector2(126.0, -28.0), Color(0.86, 0.95, 1.0, 0.10), -8)


func _configure_final_boss_flow() -> void:
	_duel = Duel.new()
	_duel.name = "SummitDuel"
	add_child(_duel)
	if GameManager.has_story_flag(_FINAL_BOSS_DEFEATED_FLAG):
		GameManager.set_story_flag("mentor_unmasked")
		_final_boss_fight_active = false
		_ending_sequence_started = true
		if is_instance_valid(_snow_king):
			_snow_king.queue_free()
		_set_final_boss_gate_locked(_FINAL_ENTRY_GATE_NAME, false)
		var trigger := _get_final_boss_trigger()
		if trigger != null:
			trigger.set_deferred("monitoring", false)
		refresh_home_pass()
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
			"landmark": "迎风雪坡、铜月石拱与山脊气流",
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
			"name": "断冠前阶",
			"landmark": "末程营火石、药箱旗与断冠碑",
			"challenge_flag": _FINAL_BOSS_INTRO_SEEN_FLAG,
			"rect": Rect2(2400, -160, 450, 1280),
			"camera": Rect2(2050, -160, 1450, 1040),
			"exits": [
				make_room_exit("antechamber_to_steps", Vector2(2400, 600), "left", "crown_steps", "main"),
				make_room_exit("antechamber_to_arena", Vector2(2850, 320), "right", "snow_king_arena", "main"),
			],
		},
		{
			"id": "snow_king_arena",
			"name": "雪冠山门",
			"landmark": "折断的冠冕与双旗",
			"challenge_flag": _FINAL_BOSS_DEFEATED_FLAG,
			"rect": Rect2(2850, -160, 1250, 1280),
			"camera": Rect2(2340, -160, 2360, 1040),
			"exits": [
				make_room_exit("arena_to_antechamber", Vector2(2850, 320), "left", "throne_antechamber", "boss"),
				make_room_exit("arena_to_descent", Vector2(4100, 560), "right", "new_snow_descent", "boss", "", _FINAL_BOSS_DEFEATED_FLAG),
			],
		},
		{
			"id": "new_snow_descent",
			"name": "归程新雪道",
			"landmark": "双缆车站、顺风雪流与山脚新路标",
			"challenge_flag": _DESCENT_TRIAL_FLAG,
			"rect": Rect2(4100, -160, 3900, 1280),
			"camera": Rect2(3540, -160, 4460, 1280),
			"exits": [
				make_room_exit("descent_to_arena", Vector2(4100, 560), "left", "snow_king_arena", "boss", "", _FINAL_BOSS_DEFEATED_FLAG),
				make_room_exit("descent_to_victory", _exit_portal.position, "right", "ending_village", "portal"),
			],
		},
	]
	for room in definitions:
		if room.id=="new_snow_descent":
			room.exits.append(make_room_exit("descent_to_ribbon",Vector2(5090,326),"up","summit_ribbon","branch"))
	var ribbon := PackedVector2Array([Vector2(5090,140)])
	for span in FLAG_WALK:
		for p: Vector2 in span:
			ribbon.append(p + Vector2.DOWN * 12)
	ribbon.append(Vector2(6250,140))
	definitions.append({"id":"summit_ribbon","name":"归乡旗栈","landmark":"两列风绳中间的断栈",
		"rect":Rect2(5090,140,1160,275),"outline":ribbon,"camera":Rect2(4510,20,2330,1000),
		"exits":[make_room_exit("ribbon_to_descent",Vector2(6250,401),"down","new_snow_descent","main")]})
	preload("res://scripts/systems/FlagRun.gd").install(self,definitions,true)
	preload("res://scripts/systems/KeeperChamber.gd").install(self,definitions,"SnowyPeak")
	setup_map_rooms(definitions)

func _ensure_descent_route_options() -> void:
	if has_node("GeneratedDescentRoutes"):
		return
	var routes := Node2D.new()
	routes.name = "GeneratedDescentRoutes"
	add_child(routes)
	for column_data in [
		["HighSnowJetA", Vector2(4230, 516)],
		["HighSnowJetB", Vector2(5690, 520)],
	]:
		var column := _WIND_COLUMN_SCENE.instantiate()
		column.name = String(column_data[0])
		column.position = column_data[1]
		# Jump into the fast route; skiing onto either lift stays out of the jet.
		column.column_size = Vector2(230, 286)
		column.jump_entry = true
		column.lift_speed = -540.0
		column.horizontal_force = 80.0
		column.max_horizontal_speed = 900.0
		var pennant := Pennant.new()
		pennant.name = "WindSilk"
		var launch: float = column.position.x - column.column_size.x * 0.72
		var bed: PackedVector2Array = $HomewardRun/Profile.polygon.slice(0, -2)
		if _takeoffs.size() == 1:
			bed = Fields.profile($ShelfA)
			var scour := Node2D.new()
			scour.name = "WindScour"
			scour.z_index = -1
			scour.draw.connect(_draw_wind_scour.bind(scour, bed, launch))
			routes.add_child(scour)
		routes.add_child(column)
		var y := preload("res://scripts/systems/RidgeContour.gd").height_at(bed, launch)
		pennant.position = Vector2(launch, y) - column.position
		pennant.z_index = -1
		column.add_child(pennant)
		_takeoffs.append(pennant)
	# A quiet upper line for the ride home. A missed hop feeds the existing wind valley.
	for segment in FLAG_WALK:
		var rail := preload("res://scripts/systems/SnowCrossing.gd").new()
		rail.position = segment[0]
		rail.z_index = -1
		rail.profile = rail.transform.affine_inverse() * PackedVector2Array(segment)
		rail.rope_rail = true
		routes.add_child(rail)
		const Span := preload("res://scripts/systems/TrailUnderpass.gd")
		var bed: PackedVector2Array = $ShelfA.transform * $ShelfA.profile if rail.position.x < 5800 else $HomewardRun/Profile.polygon.slice(0, -2)
		Span.span(routes, Span.TIMBER, rail.transform * rail.profile, bed, -5, rail.position.x > 5800)
	_dress_homeward(routes)


# The existing jet owns the launch. Follow the ledge under the flag walk
# with wind-packed snow, without adding another contact or impulse.
func _draw_wind_scour(face: Node2D, bed: PackedVector2Array, launch: float) -> void:
	var slope := PackedVector2Array()
	for p in bed:
		if p.x >= 5190 and p.x <= 5710:
			slope.append(p)
	preload("res://scripts/systems/Firn.gd").crest(face, slope, 38, Color("#dce8fa"), true)
	Patch.Cut.bank(face, slope, launch - 92, Patch.Cut.WIND[1], 250, 1.0, Patch.Cut.MARGINS)


func _dress_homeward(routes: Node2D) -> void:
	const Depth := preload("res://scripts/patrol/PassDepth.gd")
	const Bell := preload("res://scripts/patrol/ClimbBell.gd")
	var home: PackedVector2Array = $HomewardRun/Profile.polygon.slice(0, -2)
	var ribbon := PackedVector2Array(FLAG_WALK[0])
	Bell.hang(routes, _player, ribbon, 5380, 1)
	Bell.hang(routes, _player, home, 6065, 1)
	Bell.hang(routes, _player, home, 6760, 1)
	Depth.Cable.span(routes, _player, Vector2(6010,197), 880, false, 2)
	Depth.Cable.span(routes, _player, Vector2(7030,696), 1070, false, 3)
	Depth.along(routes, _player, 1, home, 5430, 8160, 86)

func _lay_peak_snow() -> void:
	var snow := Fields.new(_player)
	# Keep the bandage stop and a ski length beyond its reach on dry snow.
	# The ice ends before the duel on the oracle's rise.
	snow.cover(self, $SummitSpine/Profile.polygon.slice(0, -2), 1680, 1840, Patch.ICE)
	snow.ridge(self, PackedVector2Array($MountainWell.route.runout), 2020)

	var passage := $RescuePassage
	snow.cover(passage, passage.floor_line, 810, 1160, Patch.ICE, false, 0)
	snow.ridge(passage, Fields.profile($RescuePassage/Foldback), 1940, -1)
	var rear := $RescuePassage/BackMountain
	snow.ridge(rear, PackedVector2Array(rear.route.decks[0]), 794)
	var well := $MountainWell
	snow.cover(well, PackedVector2Array(well.route.bed), 1080, 1680, Patch.ICE)
	# Only the moon terrace has sky above it. Jump back across its broken arch.
	snow.ridge(well, PackedVector2Array(well.route.ledges[3]), 1480, -1)
	snow.cover($SummitWorkshop, $SummitWorkshop.snow, 440, 1540, Patch.ICE)

	# The lift landings separate the two glacial basins. The high route
	# follows the actual ledges, not the valley beneath the flag walk.
	var home: PackedVector2Array = $HomewardRun/Profile.polygon.slice(0, -2)
	snow.cover(self, home, 4720, 5650, Patch.ICE)
	snow.cover(self, home, 6200, 7300, Patch.ICE)
	# Take off beyond the lift and meet the rising bank of the first basin.
	# The second basin drops away just as ShelfB closes over a fast skier.
	var shoulder := PackedVector2Array([Patch.Land.foot(home, 4560), Patch.Land.foot(home, 4650)])
	snow.ridge(self, shoulder, 4600)
	snow.ridge(self, Fields.profile($ShelfA).slice(1), 4800)
	snow.ridge($GeneratedDescentRoutes, PackedVector2Array(FLAG_WALK[0]), 5565)
	snow.cover(self, Fields.profile($ShelfB), 6440, 7310, Patch.ICE, true)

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
		if px >= 3630.0 and px < _DESCENT_TRIAL_START_X:
			_takeoffs[0].guide(_player.velocity.x, _DESCENT_TRIAL_MIN_START_SPEED, INF)
		if px >= _DESCENT_TRIAL_START_X and px <= _DESCENT_TRIAL_START_WINDOW_END_X \
				and _player.velocity.x >= _DESCENT_TRIAL_MIN_START_SPEED:
			_descent_trial_active = true
			_first_shelf_crossed = false
			_second_shelf_crossed = false
			_takeoffs[1].reset()
			_descent_trial_elapsed = 0.0
		return
	# A fast valley run always gets home, but only a traverse of both ridges
	# earns the high-line stamp. Cancel quietly when dropping to the snowbed.
	if not _first_shelf_crossed and px >= 4600.0 and px < 5200.0 and _player.position.y <= 434.0:
		_first_shelf_crossed = true
		_takeoffs[0].cross_gate(true)
	if _first_shelf_crossed and px < 5690.0:
		_takeoffs[1].guide(_player.velocity.x, _DESCENT_TRIAL_MIN_START_SPEED, INF)
	if px >= 5200.0 and not _first_shelf_crossed:
		_takeoffs[0].cross_gate(false)
		_descent_trial_active = false
		return
	if px >= 6250.0 and px <= 6750.0:
		if _player.position.y > 484.0:
			_takeoffs[1].cross_gate(false)
			_descent_trial_active = false
			return
		if not _second_shelf_crossed:
			_second_shelf_crossed = true
			_takeoffs[1].cross_gate(true)
	_descent_trial_elapsed += delta
	if px >= _DESCENT_TRIAL_FINISH_X and _second_shelf_crossed and _descent_trial_elapsed <= _DESCENT_TRIAL_TIME_LIMIT:
		complete_descent_trial()
	elif _descent_trial_elapsed > _DESCENT_TRIAL_TIME_LIMIT or _player.velocity.x < -20.0:
		_descent_trial_active = false
		GameManager.developer_status_message = "连滑中断"

func complete_descent_trial(
	persist_progress: bool = true,
	play_chime: bool = true
) -> bool:
	if GameManager.has_story_flag(_DESCENT_TRIAL_FLAG):
		return false
	_descent_trial_active = false
	GameManager.set_story_flag(_DESCENT_TRIAL_FLAG, true)
	GameManager.add_gold(35)
	GameManager.gain_exp(200)
	if play_chime:
		SoundManager.play_narrative_chime()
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

func can_retry_court() -> bool:
	return super.can_retry_court() or (_duel != null and _duel.active and _active_map_room_id == _court_id)

func refresh_home_pass() -> void:
	var open := not _duel.active
	_set_final_boss_gate_locked(_FINAL_EXIT_GATE_NAME, not open)
	_set_post_boss_savepoints_enabled(open)
	_set_exit_portal_unlocked(open)
	_set_final_ending_visuals_visible(open)
	if not open or not GameManager.has_story_flag(_FINAL_BOSS_DEFEATED_FLAG):
		return
	if not has_node("MentorOnSkis"):
		var partner := preload("res://scripts/systems/MentorTracks.gd").new()
		partner.name = "MentorOnSkis"
		partner.red_scarf = not GameManager.has_story_flag(Fate.CLEAR) and not GameManager.has_story_flag(Fate.PRINT)
		add_child(partner)
	if GameManager.has_story_flag(Fate.CLEAR):
		$MentorOnSkis.red_scarf = false
		_light_homeward_run()

func _light_homeward_run() -> void:
	var vista := $MountainVista
	if vista.horizon.material != null:
		return
	var sky := load("res://assets/generated/backgrounds/crown_starlight.webp") as Texture2D
	var aurora := ShaderMaterial.new()
	aurora.shader = preload("res://scripts/effects/CrownSky.gdshader")
	vista.horizon.texture = sky
	vista.horizon.material = aurora
	vista.divide.modulate = Color("#778cc5")
	$ExposedMountainside.modulate = Color("#bdd6ff")
	$GeneratedPeakWorld.modulate = Color("#adbfe3")
	_final_ending_visuals.get_node("DawnBeam").hide()
	var streaks := $GeneratedPeakWorld.get_node_or_null("PeakJetstream") as CanvasItem
	if streaks:
		streaks.hide()
	$FlagRun.light_pass(sky,aurora)
	$CourtReturn.mouth.glimpse(sky,Vector2(0.62,0.24),Vector2(0.39,0.47))
	$CourtMouth.mouth.glimpse(sky,Vector2(0.38,0.14),Vector2(0.31,0.24))

func _on_final_boss_defeated() -> void:
	if _ending_sequence_started:
		return
	_ending_sequence_started = true
	GameManager.set_story_flag(_FINAL_BOSS_DEFEATED_FLAG, true)
	_final_boss_fight_active = false
	_set_final_boss_gate_locked(_FINAL_ENTRY_GATE_NAME, false)
	StoryLogManager.add_postscript(_FINAL_BOSS_IDENTITY_ENTRY_ID,"\n".join(_ENDING_QUOTES))
	_duel.after_crown()
	SoundManager.play_home_bell(false)
	create_tween().tween_callback(SoundManager.play_home_bell.bind(true)).set_delay(0.48)

func _on_exit_portal_reached(body: Node) -> void:
	if _victory_cg_triggered or not body.is_in_group("player") or _duel.active or GameManager.death_retry_pending:
		return
	if not GameManager.has_story_flag(_FINAL_BOSS_DEFEATED_FLAG):
		return
	_victory_cg_triggered = true
	_player.pull_up_at_home()
	Fate.arrive()
	GameManager.respawn_scene = "res://scenes/maps/EndingVillage.tscn"
	GameManager.respawn_position = Vector2.ZERO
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
		Vector2(3530.0, 80.0),
		Vector2(64.0, 488.0),
		false
	))
	var frame := arena.get_node(_FINAL_EXIT_GATE_NAME + "/CrownArch") as Sprite2D
	var foot := frame.global_position - Vector2.DOWN * 8
	preload("res://scripts/systems/SnowContact.gd").drift(frame, Transform2D(0.0, foot), 206)
	_add_final_boss_trigger(arena)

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

	const ART := preload("res://scripts/systems/AlpineStructures.gd")
	# Both grilles sink into the same snow shelf. Leave the downhill
	# arch standing when the king opens the road home.
	var sill := Vector2(0, 320.0 - node_position.y)
	var gate := ART.place(body, "Visual", ART.GRILLE, sill + Vector2.DOWN * 6,
			Vector2(104, 219), Color("#a6b3c2"), -4)
	if node_name == _FINAL_EXIT_GATE_NAME:
		ART.place(body, "CrownArch", ART.LOCK_ARCH, sill + Vector2.DOWN * 8,
				Vector2(212, 278), Color("#cbd3e4"), -3)
	gate.visible = not start_disabled
	return body

func _add_final_boss_trigger(arena: Node) -> void:
	var trigger := Area2D.new()
	trigger.name = _FINAL_ARENA_TRIGGER_NAME
	trigger.position = preload("res://scripts/systems/KeeperChamber.gd").THRESHOLD + Vector2.UP*60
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

	var rays := GradientTexture2D.new()
	rays.gradient = Gradient.new()
	rays.gradient.colors = PackedColorArray([Color(1,0.84,0.60,0.27), Color(1,0.91,0.77,0)])
	rays.fill = GradientTexture2D.FILL_RADIAL
	rays.fill_from = Vector2(0.5,0.5)
	rays.fill_to = Vector2(1.0,0.5)
	var dawn := Sprite2D.new()
	dawn.name = "DawnBeam"
	dawn.texture = rays
	dawn.position = Vector2(3770,160)
	dawn.rotation = -0.62
	dawn.scale = Vector2(720,2150) / rays.get_size()
	dawn.z_index = -3
	visuals.add_child(dawn)

func _set_final_ending_visuals_visible(is_visible: bool) -> void:
	$StorySteleNoCrown.visible = is_visible
	if _final_ending_visuals != null:
		_final_ending_visuals.visible = is_visible

func _on_final_boss_trigger_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	if GameManager.has_story_flag(_FINAL_BOSS_DEFEATED_FLAG):
		return
	_lock_final_boss_arena()
	var trigger := _get_final_boss_trigger()
	if trigger != null:
		trigger.set_deferred("monitoring", false)
	_record_final_boss_identity()
	if not GameManager.has_story_flag(_FINAL_BOSS_INTRO_SEEN_FLAG):
		GameManager.set_story_flag(_FINAL_BOSS_INTRO_SEEN_FLAG, true)
		$HUD.show_echo(Book.CROWN_QUESTION, "雪王")
		if is_instance_valid(_snow_king) and _snow_king.has_method("play_narrative_intro_pose"):
			_snow_king.play_narrative_intro_pose()

func _record_final_boss_identity() -> void:
	StoryLogManager.record_entry(
		_FINAL_BOSS_IDENTITY_ENTRY_ID,
		"最后一扇门",
		Book.CROWN_SIGHT + "\n\n" + Book.CROWN_QUESTION + "\n" + Book.CROWN_HAND + Book.LAST_GATE,
		"无冠圣堂",
		"守锁者身份"
	)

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
	var visual := gate.get_node_or_null("Visual") as CanvasItem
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
	_exit_portal.get_node("TrailProp").set_barred(not is_unlocked)
	if is_unlocked and _exit_portal.has_method("refresh_requirement_display"):
		_exit_portal.call_deferred("refresh_requirement_display")
