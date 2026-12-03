extends "res://scripts/systems/BaseMap.gd"

const _MAP_VISUAL_HELPER := preload("res://scripts/systems/MapVisualHelper.gd")
const Section := preload("res://scripts/systems/RidgeContour.gd")
const _TRAINING_SURFACE_TEXTURE := "res://assets/generated/terrain/training_powder_surface.png"
const _TRAINING_FOREGROUND_TEXTURE := "res://assets/generated/foregrounds/training_bell_foreground.png"
const _REMOVED_SAVEPOINT_XS: Array[float] = [1200.0, 2630.0, 2860.0]
const _REMOVED_SAVEPOINT_TOLERANCE: float = 96.0
const _SAFE_RESPAWN_Y: float = 656.0
const _ENTRY_VALLEY_RIGHT: float = 5360.0
const _ENTRY_VALLEY_BOTTOM: float = 1160.0
const _CONTROL_CHALLENGE_FLAG := "training_control_gate_complete"
const _STRIKE_CHALLENGE_FLAG := "training_snowflow_strike_complete"
const _CONTROL_TIME_LIMIT := 15.0
const _STRIKE_TARGET_POSITION := Vector2(2480.0, 700.0)
const _STRIKE_TARGET_RADIUS := 175.0
const _TRAINING_FIRST_GOLD := 25
const _TRAINING_FIRST_EXP := 60
const _TRAINING_REPEAT_GOLD := 6
const _TRAINING_REPEAT_EXP := 15
const _CONTROL_GATE_RULES: Array[Dictionary] = [
	{"position": Vector2(1340, 522), "size": Vector2(90, 125), "base": Vector2(1340, 561), "min": 0.0, "max": 1.0},
	{"position": Vector2(1572, 397), "size": Vector2(90, 125), "base": Vector2(1572, 436), "min": 0.10, "max": 0.74},
	{"position": Vector2(1990, 484), "size": Vector2(100, 135), "base": Vector2(1990, 529), "min": 0.38, "max": 0.90},
	{"position": Vector2(2370, 630), "size": Vector2(100, 180), "base": Vector2(2370, 688), "min": 0.28, "max": 0.80},
]

var _control_active: bool = false
var _control_stage: int = 0
var _control_elapsed: float = 0.0
var _control_reward_cooldown: float = 0.0
var _strike_reward_cooldown: float = 0.0
var _training_notice_cooldown: float = 0.0
var _strike_feedback_cooldown: float = 0.0
var _strike_target_root: Node2D = null

var _dawn: Sprite2D

func _ready() -> void:
	$GroundLeft/Visual.polygon = $GroundLeft/Shape.polygon
	$PassRunout/Visual.polygon = $PassRunout/Shape.polygon
	var apron := Node2D.new()
	apron.z_index = -1
	apron.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	apron.draw.connect(_draw_cabin_drift.bind(apron))
	$GroundLeft.add_child(apron)
	$GorgeRecoveryGust/ColumnVisual.hide()
	for path: Line2D in [$GorgeRecoveryGust/RibbonA, $GorgeRecoveryGust/RibbonB]:
		var curve := Curve2D.new()
		for point in path.points:
			curve.add_point(point*Vector2(0.54,1),Vector2(0,19),Vector2(0,-19))
		path.points = curve.get_baked_points()
		path.modulate.a = 0.58
		path.antialiased = true
	$SavePoint1/SaveBeacon.hide()
	$SavePointBellShelter/SaveBeacon.hide()
	var stone := $StorySteleIntro
	for child in stone.get_children():
		if child is Polygon2D or child is Line2D:
			child.scale = Vector2(0.56, 0.63)
			child.z_as_relative = false
			child.z_index = -3
	stone.get_node("SteleBeacon").hide()
	stone.get_node("StoneBody").color = Color("#647487")
	stone.get_node("StoneCap").color = Color("#dcecf2")
	stone.get_node("PromptLabel").position.y = -120
	_correct_removed_savepoint2_respawn_if_needed()
	_build_entry_valley_extension()
	super._ready()
	_setup_map_rooms()
	_setup_noncombat_interaction()
	_upgrade_training_snow_texture()
	_add_entry_valley_landmarks()
	_setup_training_challenges()
	$PostHouseRest.rested.connect(_deliver_last_post)

func _deliver_last_post() -> void:
	if not GameManager.has_story_flag("viaduct_last_mailbag") or GameManager.has_story_flag("viaduct_mail_delivered"):
		return
	GameManager.set_story_flag("viaduct_mail_delivered", true)
	StoryLogManager.record_entry("viaduct_last_delivery", "末班回执",
		"回执上只有歪歪扭扭的两行字：“药已经收到。请告诉开车的姐姐，今晚不用等灯。”落款是很多年前的冬天。你把回执放进窗里的空格，这一班终于到站了。",
		"背风邮沟 · 值班房", "回信", false)
	NotificationManager.show_item_acquired("末班回执", "窗后的人收下了邮袋。回信已收入日志。")

func _process(delta: float) -> void:
	super._process(delta)
	_frame_dawn()
	_control_reward_cooldown = maxf(_control_reward_cooldown - delta, 0.0)
	_strike_reward_cooldown = maxf(_strike_reward_cooldown - delta, 0.0)
	_training_notice_cooldown = maxf(_training_notice_cooldown - delta, 0.0)
	_strike_feedback_cooldown = maxf(_strike_feedback_cooldown - delta, 0.0)
	if not _control_active:
		return
	_control_elapsed += delta
	if _control_elapsed > _CONTROL_TIME_LIMIT:
		_fail_control_challenge("雪门已经暗下去，返回第一道门可以重新开始。")
	elif is_instance_valid(_player) and _player.global_position.x < 1220.0:
		_control_active = false
		_control_stage = 0

func get_rest_pacing_plan() -> Array[Dictionary]:
	return [
		{"from": "SavePoint1", "to": "SavePointBellShelter", "target_seconds": 115.0},
		{"from": "SavePointBellShelter", "to": "PostHouseRest", "target_seconds": 90.0},
	]

func _upgrade_training_snow_texture() -> void:
	_MAP_VISUAL_HELPER.add_snow_texture_to_collision_terrain(self, _TRAINING_SURFACE_TEXTURE, Vector2(0.90, 0.90), 0.075)
	_MAP_VISUAL_HELPER.apply_terrain_snow_profiles(self, Color("#d9f2ff"), 0.32)
	for node in find_children("Visual", "Polygon2D", true, false):
		var skin := node as Polygon2D
		if not skin.get_parent() is StaticBody2D or not skin.texture:
			continue
		if skin.get_parent().name not in [&"WestCap", &"EastCap"]:
			skin.color = Color("#9abed8")
		# All trail polygons here start with a west-to-east collision profile.
		var edge := PackedVector2Array()
		for point in skin.polygon:
			if not edge.is_empty() and point.x <= edge[-1].x:
				break
			edge.append(point)
		if edge.size() > 1:
			skin.draw.connect(_draw_powder.bind(skin, edge))

func _draw_cabin_drift(apron: Node2D) -> void:
	# At the doorstep the rock is buried. Let it reappear gradually over the first roll.
	var profile: PackedVector2Array = $GroundLeft/Shape.polygon
	var snow: Texture2D = $Background/Dawn.texture
	for i in range(1, profile.size() - 2):
		var a := profile[i - 1]
		var b := profile[i]
		var points := PackedVector2Array([a, b, Vector2(b.x, 1160), Vector2(a.x, 1160)])
		var uv := PackedVector2Array()
		var colors := PackedColorArray()
		for p in points:
			var amount := 1.0 - smoothstep(270.0, 1030.0, p.x)
			var depth := clampf((p.y - 660) / 500, 0, 1)
			uv.append(Vector2((p.x + 140) / 1590, 0.903 + depth * 0.094))
			colors.append(Color(1.11, 1.12, 1.10, amount * (1.0 - 0.56 * depth)))
		apron.draw_polygon(points, colors, uv, snow)

func _draw_powder(skin: Polygon2D, edge: PackedVector2Array) -> void:
	# Share the depth at adjoining vertices instead of capping each segment separately.
	var surface := PackedVector2Array([edge[0]])
	for i in range(1, edge.size()):
		var count := ceili(edge[i - 1].distance_to(edge[i]) / 12.0)
		for j in range(1, count + 1):
			surface.append(edge[i - 1].lerp(edge[i], float(j) / count))
	for layer in [0, 1]:
		var strip := surface.duplicate()
		for i in range(surface.size() - 1, -1, -1):
			var x := surface[i].x + skin.global_position.x
			var depth := 14 + 3.8 * sin(x * 0.033) + 1.6 * sin(x * 0.093)
			if layer == 0:
				depth += 5 + 2 * cos(x * 0.052)
			strip.append(surface[i] + Vector2.DOWN * depth)
		skin.draw_colored_polygon(strip, Color("#adcfe4") if layer == 0 else Color("#e4f2fb"))
	skin.draw_polyline(surface, Color("#fffdfa"), 3, true)

func _build_entry_valley_extension() -> void:
	if has_node("EntryValleyTerrain"):
		return
	var terrain := Node2D.new()
	terrain.name = "EntryValleyTerrain"
	add_child(terrain)
	_add_terrain_mass(
		terrain,
		"CedarValleyMass",
		PackedVector2Array([
			Vector2(3040, 680),
			Vector2(3170, 710),
			Vector2(3330, 790),
			Vector2(3490, 775),
			Vector2(3620, 730),
		]),
		_ENTRY_VALLEY_BOTTOM,
		Color(0.38, 0.55, 0.72, 1.0)
	)
	_add_terrain_mass(
		terrain,
		"BellShelterMass",
		PackedVector2Array([
			Vector2(3620, 730),
			Vector2(3740, 720),
			Vector2(3880, 720),
			Vector2(4000, 735),
		]),
		_ENTRY_VALLEY_BOTTOM,
		Color(0.34, 0.50, 0.66, 1.0)
	)
	var bed := PackedVector2Array([Vector2(4000,735), Vector2(4070,711), Vector2(4140,646),
		Vector2(4190,616),Vector2(4220,605),Vector2(4255,617),Vector2(4325,684),
		Vector2(4415,753),Vector2(4490,823),Vector2(4580,877),Vector2(4670,900),
		Vector2(4790,887),Vector2(4920,821),Vector2(5060,735),Vector2(5120,723),
		Vector2(5210,700),Vector2(_ENTRY_VALLEY_RIGHT,680)])
	_add_terrain_mass(terrain,"GorgeRunout",bed,_ENTRY_VALLEY_BOTTOM,Color(0.38,0.55,0.72))
	var west := PackedVector2Array([Vector2(4225,550),Vector2(4270,544),Vector2(4350,554),
		Vector2(4420,571),Vector2(4480,568),Vector2(4550,554),Vector2(4600,551),Vector2(4695,564)])
	var east := PackedVector2Array([Vector2(4762,576),Vector2(4800,580),Vector2(4860,605),
		Vector2(4940,653),Vector2(5000,680),Vector2(5060,711),Vector2(5120,723)])
	_carve_ridge(terrain,"InspectionRidge",west,bed,48)
	_carve_ridge(terrain,"EastGorgeRim",east,bed,43)
	var lookout := PackedVector2Array([Vector2(4470,311),Vector2(4520,296),
		Vector2(4580,286),Vector2(4650,288),Vector2(4710,299),Vector2(4740,309)])
	_carve_ridge(terrain,"MentorObservatoryShelf",lookout,west,47)
	_add_terrain_mass(terrain, "PostRoadSnowBed", PackedVector2Array([
		Vector2(5360, 680), Vector2(5500, 717), Vector2(5710, 790),
		Vector2(5860, 790), Vector2(6100, 861), Vector2(6270, 904),
		Vector2(6440, 904), Vector2(6610, 861), Vector2(6810, 849),
		Vector2(7000, 867), Vector2(7270, 809), Vector2(7520, 742),
		Vector2(7710, 686), Vector2(8040, 686),
	]), _ENTRY_VALLEY_BOTTOM, Color(0.36, 0.51, 0.62))

func _carve_ridge(parent: Node2D, id: String, edge: PackedVector2Array, bed: PackedVector2Array, depth: float) -> void:
	var ridge := Section.new()
	ridge.name = id
	ridge.position = edge[0]
	ridge.thickness = depth
	ridge.rock_frame = Rect2(4225,286,895,620)
	ridge.z_index = -3
	for p in edge:
		ridge.profile.append(p - ridge.position)
	for p in bed:
		ridge.valley_floor.append(p - ridge.position)
	parent.add_child(ridge)

func _add_terrain_mass(
		parent: Node2D,
		terrain_name: String,
		surface_points: PackedVector2Array,
		bottom_y: float,
		color: Color
) -> void:
	if surface_points.size() < 2:
		return
	var polygon_points := PackedVector2Array(surface_points)
	polygon_points.append(Vector2(surface_points[-1].x, bottom_y))
	polygon_points.append(Vector2(surface_points[0].x, bottom_y))
	var body := StaticBody2D.new()
	body.name = terrain_name
	parent.add_child(body)
	var collision := CollisionPolygon2D.new()
	collision.name = "Collision"
	collision.polygon = polygon_points
	body.add_child(collision)
	var visual := Polygon2D.new()
	visual.name = "Visual"
	visual.polygon = polygon_points
	visual.color = color
	visual.z_index = -1
	body.add_child(visual)

func _add_entry_valley_landmarks() -> void:
	if has_node("GeneratedEntryValleyWorld"):
		return
	var world := Node2D.new()
	world.name = "GeneratedEntryValleyWorld"
	world.z_index = -12
	add_child(world)
	_dawn = Sprite2D.new()
	_dawn.name = "Dawn"
	_dawn.centered = false
	_dawn.texture = preload("res://assets/generated/backgrounds/snow_mountain_parallax_dawn.png")
	_dawn.modulate = Color(0.96, 0.98, 1.0, 0.87)
	$Background.add_child(_dawn)
	_frame_dawn()
	_MAP_VISUAL_HELPER.add_region_foreground_set(
		world, "TrainingBellForegroundSet", _TRAINING_FOREGROUND_TEXTURE,
		[
			{"position": Vector2(397, 578), "scale": 0.48, "z_index": -2},
			{"position": Vector2(3720, 622), "scale": 0.48, "flip_h": true, "z_index": -2},
		],
		0, Rect2(0, 120, _ENTRY_VALLEY_RIGHT, 820), Color(0.92, 0.98, 1.0, 0.48)
	)
	for pine in [
		["CedarA", Vector2(3190, 734), 0.82],
		["CedarB", Vector2(3430, 797), 1.08],
		["CedarC", Vector2(3580, 759), 0.72],
		["ShelterPine", Vector2(3980, 752), 0.90],
		["PassPine", Vector2(5120, 745), 0.78],
	]:
		_add_snow_pine(world, String(pine[0]), pine[1], float(pine[2]))
	world.draw.connect(_draw_trestles.bind(world))

# A single skyline moves with the camera, including at the room clamps.
func _frame_dawn() -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var screen := get_viewport_rect().size
	var tex := _dawn.texture.get_size()
	var zoom := maxf(screen.x * 1.38 / tex.x, screen.y * 1.04 / tex.y)
	_dawn.scale = Vector2.ONE * zoom
	var center := cam.get_screen_center_position()
	var progress := clampf(center.x / camera_limit_right, 0.0, 1.0)
	_dawn.position = (screen - tex * zoom) * Vector2(progress, clampf(center.y / 1120, 0, 1))

func _draw_trestles(world: Node2D) -> void:
	Section.draw_scree(world,PackedVector2Array([Vector2(4000,752),Vector2(4122,675),
		Vector2(4184,630),Vector2(4225,617),Vector2(4290,603),Vector2(4356,543),
		Vector2(4383,536),Vector2(4421,467),Vector2(4454,443),Vector2(4488,389),
		Vector2(4518,370),Vector2(4562,317),Vector2(4614,308),Vector2(4662,330),
		Vector2(4690,371),Vector2(4711,384),Vector2(4744,467),Vector2(4784,515),
		Vector2(4820,535),Vector2(4872,598),Vector2(4945,664),Vector2(5030,700),
		Vector2(5102,729),Vector2(5160,747)]),1160,Color("#a2baca"))
	# Stay clear of the vent shaft. The outer beams meet the two snow-shed roofs.
	for i in [0, 1]:
		var post := Vector2(1611 + 140 * i, 285)
		var foot := Vector2(post.x, 425 if i else 418)
		_draw_brace(world, post, foot, 1 if i == 0 else -1)

func _draw_brace(world: Node2D, top: Vector2, bottom: Vector2, direction: int) -> void:
	world.draw_line(top, bottom, Color("#4d5763"), 7, true)
	world.draw_line(top - Vector2(2, 0), bottom - Vector2(2, 0), Color("#887669"), 3, true)
	world.draw_line(top + Vector2(0, 76), top + Vector2(44 * direction, 0), Color("#655c59"), 6, true)

func _add_snow_pine(parent: Node2D, pine_name: String, position: Vector2, scale_factor: float) -> void:
	var pine := Node2D.new()
	pine.name = pine_name
	pine.position = position
	pine.scale = Vector2(scale_factor, scale_factor)
	pine.z_index = -6
	parent.add_child(pine)
	var trunk := Polygon2D.new()
	trunk.name = "Trunk"
	trunk.polygon = PackedVector2Array([
		Vector2(-8, 0), Vector2(9, 0), Vector2(6, -112), Vector2(-5, -108),
	])
	trunk.color = Color(0.19, 0.24, 0.27, 0.90)
	pine.add_child(trunk)
	for layer in [
		[Vector2(0, -48), 62.0, 58.0],
		[Vector2(-3, -86), 50.0, 54.0],
		[Vector2(2, -122), 36.0, 48.0],
	]:
		var branch := Polygon2D.new()
		branch.position = layer[0]
		var half_width := float(layer[1])
		var height := float(layer[2])
		branch.polygon = PackedVector2Array([
			Vector2(-half_width, 0),
			Vector2(-half_width * 0.28, -height * 0.48),
			Vector2(-8, -height),
			Vector2(6, -height * 0.82),
			Vector2(half_width * 0.34, -height * 0.42),
			Vector2(half_width, 0),
		])
		branch.color = Color(0.10, 0.29, 0.32, 0.90)
		pine.add_child(branch)
		var snow := Line2D.new()
		snow.points = PackedVector2Array([
			Vector2(-half_width * 0.86, -2),
			Vector2(-half_width * 0.20, -height * 0.44),
			Vector2(-7, -height * 0.82),
		])
		snow.width = 5.0
		snow.default_color = Color(0.88, 0.97, 1.0, 0.72)
		snow.joint_mode = Line2D.LINE_JOINT_ROUND
		branch.add_child(snow)

func _correct_removed_savepoint2_respawn_if_needed() -> void:
	if not GameManager.respawn_scene.is_empty() and GameManager.respawn_scene != scene_file_path:
		return
	if not _is_removed_savepoint2_respawn(GameManager.respawn_position):
		return
	GameManager.respawn_position = _get_safe_respawn_after_removed_savepoint2()
	SaveSystem.save()

func _is_removed_savepoint2_respawn(respawn_position: Vector2) -> bool:
	for savepoint_x in _REMOVED_SAVEPOINT_XS:
		if absf(respawn_position.x - savepoint_x) <= _REMOVED_SAVEPOINT_TOLERANCE:
			return true
	return false

func _get_safe_respawn_after_removed_savepoint2() -> Vector2:
	var nearest: Node2D = null
	var nearest_distance := INF
	for node_name in ["SavePoint1", "SavePointBellShelter"]:
		var save_point := get_node_or_null(node_name) as Node2D
		if save_point == null:
			continue
		var distance := absf(GameManager.respawn_position.x - save_point.global_position.x)
		if nearest == null or distance < nearest_distance:
			nearest = save_point
			nearest_distance = distance
	if nearest != null:
		return Vector2(nearest.global_position.x, _SAFE_RESPAWN_Y)
	return Vector2(200.0, _SAFE_RESPAWN_Y)

func _setup_training_challenges() -> void:
	if has_node("GeneratedTrainingChallenges"):
		return
	var training := Node2D.new()
	training.name = "GeneratedTrainingChallenges"
	training.z_index = 3
	add_child(training)

	for gate_index in range(_CONTROL_GATE_RULES.size()):
		var rule: Dictionary = _CONTROL_GATE_RULES[gate_index]
		var flag := Node2D.new()
		flag.name = "ControlGate%d" % gate_index
		flag.position = rule["base"]
		flag.draw.connect(_draw_slalom_pole.bind(flag,gate_index))
		training.add_child(flag)
		_create_control_gate(
			training,
			"ControlGateArea%d" % gate_index,
			rule["position"],
			rule["size"],
			gate_index
		)

	_create_strike_target(training)
	if is_instance_valid(_player) and _player.has_signal("attack_performed"):
		_player.connect("attack_performed", Callable(self, "_on_player_attack_performed"))
	_refresh_training_progress()

func _setup_map_rooms() -> void:
	if has_node("MapRooms"):
		return
	var definitions: Array[Dictionary] = [
		{
			"id": "training_yard",
			"name": "废弃训练场",
			"landmark": "雪坡风铃与红旗",
			"challenge": "取得雪镜，熟悉基础滑行与跳跃",
			"rect": Rect2(0, -180, 1280, 1340),
			"camera": Rect2(0, -180, 1420, 1180),
			"exits": [
				_make_room_exit("yard_to_ridge", Vector2(1280, 650), "right", "training_ridge", "main"),
			],
		},
		{
			"id": "training_ridge",
			"name": "训练山脊",
			"landmark": "四道雪门与雪沟斩击靶",
			"challenge": "完成控速穿门与带速斩击",
			"challenge_flag": "training_room_mastered",
			"rect": Rect2(1280, -180, 1320, 1340),
			"camera": Rect2(900, -180, 2000, 1180),
			"exits": [
				_make_room_exit("ridge_to_yard", Vector2(1280, 650), "left", "training_yard", "main"),
				_make_room_exit("ridge_to_pass", Vector2(2600, 680), "right", "mountain_pass", "main"),
				_make_room_exit("west_to_shed", Vector2(1390,670), "right", "snow_shed", "branch"),
				_make_room_exit("crest_to_shed", Vector2(1680,407), "down", "snow_shed", "branch"),
				_make_room_exit("east_to_shed", Vector2(2150,665), "left", "snow_shed", "branch"),
			],
		},
		{
			"id":"snow_shed","name":"山腹防雪棚","landmark":"两盏油灯与屋脊透光的检修井",
			"challenge":"沿棚底穿山，或从两侧检修台跳回峰顶",
			"rect":Rect2(1390,549,610,355),"camera":Rect2(970,92,1480,850),
			"exits":[_make_room_exit("shed_to_west",Vector2(1390,670),"left","training_ridge","branch"),
				_make_room_exit("shed_to_crest",Vector2(1680,549),"up","training_ridge","branch"),
				_make_room_exit("shed_to_east",Vector2(2000,675),"right","training_ridge","branch")]},
		{
			"id": "mountain_pass",
			"name": "山口营地",
			"landmark": "补给旗与背风存档石",
			"challenge": "整理状态后进入更大的山谷",
			"rect": Rect2(2600, -180, 440, 1340),
			"camera": Rect2(2200, -180, 1320, 1180),
			"exits": [
				_make_room_exit("pass_to_ridge", Vector2(2600, 680), "left", "training_ridge", "main"),
				_make_room_exit("pass_to_cedar", Vector2(3040, 680), "right", "cedar_valley", "main"),
			],
		},
		{
			"id": "cedar_valley",
			"name": "松雪谷",
			"landmark": "覆雪雪松与缓降谷底",
			"challenge": "在长缓坡中控制速度并处理单个守卫",
			"rect": Rect2(3040, -180, 580, 1340),
			"camera": Rect2(2700, -180, 1420, 1180),
			"exits": [
				_make_room_exit("cedar_to_pass", Vector2(3040, 680), "left", "mountain_pass", "main"),
				_make_room_exit("cedar_to_shelter", Vector2(3620, 720), "right", "bell_shelter", "main"),
			],
		},
		{
			"id": "bell_shelter",
			"name": "风铃庇护所",
			"landmark": "旧钟架、补给点与安全存档石",
			"challenge": "休息、补给并阅读师父的地图批注",
			"rect": Rect2(3620, -180, 380, 1340),
			"camera": Rect2(3200, -180, 1280, 1180),
			"exits": [
				_make_room_exit("shelter_to_cedar", Vector2(3620, 720), "left", "cedar_valley", "main"),
				_make_room_exit("shelter_to_hill", Vector2(4000, 720), "right", "bell_hill", "main"),
			],
		},
		{
			"id": "bell_hill",
			"name": "钟坡",
			"landmark": "倾斜钟脊与上下路线分岔",
			"challenge": "击败坡顶守卫并选择沟底或高架",
			"rect": Rect2(4000, -180, 350, 1340),
			"camera": Rect2(3500, -180, 1280, 1180),
			"exits": [
				_make_room_exit("hill_to_shelter", Vector2(4000, 720), "left", "bell_shelter", "main"),
				_make_room_exit("hill_to_gorge", Vector2(4350, 650), "right", "lift_gorge", "branch"),
			],
		},
		{
			"id": "lift_gorge",
			"name": "旧升降沟",
			"landmark": "测风台下的雪脊与两脊之间的风口",
			"challenge": "沿高脊寻找工具箱，或顺沟底滑回主路",
			"challenge_flag": "hidden_cache_entry_valley_upper",
			"rect": Rect2(4350, 360, 550, 800),
			"camera": Rect2(3900, -60, 1320, 1210),
			"exits": [
				_make_room_exit("gorge_to_hill", Vector2(4350, 650), "left", "bell_hill", "branch"),
				_make_room_exit("gorge_to_pass", Vector2(4900, 820), "right", "glacier_pass", "shortcut"),
				_make_room_exit("gorge_to_observatory", Vector2(4600, 360), "up", "mentor_observatory", "ability", "后空翻"),
			],
		},
		{
			"id": "mentor_observatory",
			"name": "师父瞭望台",
			"landmark": "高处旧测风仪与封存工具箱",
			"challenge": "获得后空翻后返回，连续两段起跳抵达高台",
			"challenge_flag": "hidden_cache_entry_observatory",
			"rect": Rect2(4400, -180, 450, 540),
			"camera": Rect2(3980, -180, 1280, 980),
			"exits": [
				_make_room_exit("observatory_to_gorge", Vector2(4600, 360), "down", "lift_gorge", "ability", "后空翻"),
			],
		},
		{
			"id": "glacier_pass",
			"name": "第一锁山口",
			"landmark": "合流雪线与指向旧邮路的锁门碑",
			"challenge": "顺旧邮路线寻找通往冰川的东站",
			"rect": Rect2(4900, -180, 460, 1340),
			"camera": Rect2(4080, -180, 1280, 1180),
			"exits": [
				_make_room_exit("pass_to_gorge", Vector2(4900, 820), "left", "lift_gorge", "shortcut"),
				_make_room_exit("pass_to_post", Vector2(5360, 680), "right", "post_cutting", "main"),
			],
		},
		{
			"id": "post_cutting", "name": "背风邮沟",
			"challenge_flag": "viaduct_mail_delivered",
			"landmark": "暖窗值班房与高架桥墩", "challenge": "沿雪沟抵达东站，或从绞盘旁搭乘升降台",
			"rect": Rect2(5360, 530, 2120, 630), "camera": Rect2(5040, -160, 3000, 1320),
			"exits": [
				_make_room_exit("post_to_pass", Vector2(5360, 680), "left", "glacier_pass", "main"),
				_make_room_exit("post_to_deck", Vector2(5735, 518), "up", "mail_viaduct", "branch"),
				_make_room_exit("post_to_east", Vector2(7480, 748), "right", "east_post", "main"),
			],
		},
		{
			"id": "mail_viaduct", "name": "悬空运邮桥",
			"landmark": "铁锈色桁架与末班邮车信号臂", "challenge": "越过断缝取回邮袋，沿东引桥滑回雪沟",
			"challenge_flag": "viaduct_last_mailbag",
			"rect": Rect2(5360, -180, 2120, 710), "camera": Rect2(5280, -180, 2760, 1240),
			"exits": [
				_make_room_exit("deck_to_post", Vector2(5735, 518), "down", "post_cutting", "branch"),
				_make_room_exit("deck_to_east", Vector2(7480, 515), "right", "east_post", "branch"),
			],
		},
		{
			"id": "east_post", "name": "冰川东邮站",
			"landmark": "入雪的木引桥与冰川界门", "challenge": "在上、下邮路的合流处进入冰川",
			"rect": Rect2(7480, -180, 560, 1340), "camera": Rect2(6630, -160, 1410, 1320),
			"exits": [
				_make_room_exit("east_to_post", Vector2(7480, 748), "left", "post_cutting", "main"),
				_make_room_exit("east_to_deck", Vector2(7480, 515), "up", "mail_viaduct", "branch"),
				_make_room_exit("east_to_glacier", Vector2(7920, 680), "right", "glacier_maze", "portal"),
			],
		},
	]
	setup_map_rooms(definitions)

func _setup_noncombat_interaction() -> void:
	ensure_world_interaction({
		"name": "RepairFirstLockRouteMarker",
		"id": "entry_route_marker_repaired",
		"position": Vector2(5050, 720),
		"display_name": "第一锁旧路标",
		"prompt": "扶正路标",
		"completion": "歪倒的箭头重新指向冰川入口，山口的主路现在更容易辨认。",
		"style": 0,
		"gold": 12,
	})

func _make_room_exit(
		exit_id: String,
		world_position: Vector2,
		direction: String,
		target_room: String,
		kind: String,
		requirement: String = ""
) -> Dictionary:
	return make_room_exit(exit_id, world_position, direction, target_room, kind, requirement)

func _create_control_gate(
		parent: Node2D,
		gate_name: String,
		gate_position: Vector2,
		gate_size: Vector2,
		gate_index: int
) -> void:
	var area := Area2D.new()
	area.name = gate_name
	area.position = gate_position
	area.collision_layer = 0
	area.collision_mask = 2
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = gate_size
	collision.shape = shape
	area.add_child(collision)
	parent.add_child(area)
	area.body_entered.connect(_on_control_gate_body_entered.bind(gate_index))

func _draw_slalom_pole(flag: Node2D, index: int) -> void:
	var height := 37 + index % 2 * 5
	flag.draw_line(Vector2(0,2),Vector2(-3,-height-2),Color("#655955"),3,true)
	flag.draw_colored_polygon(PackedVector2Array([Vector2(-3,-height),Vector2(-20,-height+4),
		Vector2(-25,-height+9),Vector2(-3,-height+12)]),Color("#5aabb0"))

func _create_strike_target(parent: Node2D) -> void:
	_strike_target_root = Node2D.new()
	_strike_target_root.name = "SnowflowStrikeTarget"
	_strike_target_root.position = _STRIKE_TARGET_POSITION
	_strike_target_root.draw.connect(_draw_practice_bell)
	parent.add_child(_strike_target_root)

func _draw_practice_bell() -> void:
	var bell := _strike_target_root
	var timber := Color("#705750")
	bell.draw_polyline(PackedVector2Array([Vector2(-21,32),Vector2(-25,-28),Vector2(9,-33)]),timber,6,true)
	bell.draw_line(Vector2(-23,-12),Vector2(-6,-30),timber,4,true)
	bell.draw_line(Vector2(4,-32),Vector2(4,-13),Color("#545359"),2,true)
	bell.draw_colored_polygon(PackedVector2Array([Vector2(-2,-14),Vector2(8,-14),
		Vector2(12,0),Vector2(17,5),Vector2(-10,5),Vector2(-5,-1)]),Color("#c18c55"))
	bell.draw_line(Vector2(-9,4),Vector2(17,4),Color("#ebc98d"),3,true)
	bell.draw_circle(Vector2(4,7),3,Color("#6f5241"))

func _on_control_gate_body_entered(body: Node, gate_index: int) -> void:
	if body != _player or not is_instance_valid(_player):
		return
	if gate_index == 0:
		if _player.velocity.x <= 60.0:
			return
		_control_active = true
		_control_stage = 1
		_control_elapsed = 0.0
		if _training_notice_cooldown <= 0.0:
			_training_notice_cooldown = 5.0
			_pulse_training_gate(1, Color("#b1fcff"))
			NotificationManager.record_entry(
				"控速穿门",
				"沿蓝色雪线依次穿门。下坡要快，抵达平地前要把速度收回来。"
			)
		return
	if not _control_active or gate_index != _control_stage:
		return
	var ratio := _get_player_snowflow_ratio()
	var rule: Dictionary = _CONTROL_GATE_RULES[gate_index]
	var minimum_ratio := float(rule["min"])
	var maximum_ratio := float(rule["max"])
	if ratio < minimum_ratio:
		_fail_control_challenge("第 %d 道门雪势不足，需要更连贯地滑行。" % gate_index)
		return
	if ratio > maximum_ratio:
		_fail_control_challenge("第 %d 道门速度过快，提前刹车再切入。" % gate_index)
		return
	if gate_index == _CONTROL_GATE_RULES.size() - 1:
		_complete_control_challenge()
	else:
		_control_stage += 1
		_pulse_training_gate(_control_stage, Color("#b1fcff"))

func _get_player_snowflow_ratio() -> float:
	if not is_instance_valid(_player) or not _player.has_method("get_snowflow_ratio"):
		return 0.0
	return float(_player.call("get_snowflow_ratio"))

func _pulse_training_gate(index: int, tint: Color) -> void:
	var arch := get_node_or_null("GeneratedTrainingChallenges/ControlGate%d" % index) as Node2D
	if arch:
		arch.modulate = tint
		create_tween().tween_property(arch, "modulate", Color.WHITE, 0.6)

func _fail_control_challenge(reason: String) -> void:
	_pulse_training_gate(_control_stage, Color("#da966c"))
	_control_active = false
	_control_stage = 0
	NotificationManager.record_entry("控速穿门", reason)

func _complete_control_challenge() -> void:
	_control_active = false
	_control_stage = 0
	var first_completion := not GameManager.has_story_flag(_CONTROL_CHALLENGE_FLAG)
	if not first_completion and _control_reward_cooldown > 0.0:
		return
	_award_training_completion(_CONTROL_CHALLENGE_FLAG, "控速穿门", first_completion)
	_control_reward_cooldown = 4.0

func _on_player_attack_performed(world_position: Vector2, snowflow_ratio: float) -> void:
	if world_position.distance_to(_STRIKE_TARGET_POSITION) > _STRIKE_TARGET_RADIUS:
		return
	if snowflow_ratio < 0.60:
		if _strike_feedback_cooldown <= 0.0:
			_strike_feedback_cooldown = 1.8
			_strike_target_root.modulate = Color("#9aafa9")
			create_tween().tween_property(_strike_target_root, "modulate", Color.WHITE, 0.4)
			NotificationManager.record_entry(
				"斩击雪势不足",
				"让雪势达到 60% 以上，再从雪沟上方斩过目标。"
			)
		return
	var first_completion := not GameManager.has_story_flag(_STRIKE_CHALLENGE_FLAG)
	if not first_completion and _strike_reward_cooldown > 0.0:
		return
	_pulse_strike_target()
	_award_training_completion(_STRIKE_CHALLENGE_FLAG, "带速斩击", first_completion)
	_strike_reward_cooldown = 12.0

func _award_training_completion(flag_name: String, title: String, first_completion: bool) -> void:
	var gold_reward := _TRAINING_FIRST_GOLD if first_completion else _TRAINING_REPEAT_GOLD
	var exp_reward := _TRAINING_FIRST_EXP if first_completion else _TRAINING_REPEAT_EXP
	if first_completion:
		GameManager.set_story_flag(flag_name, true)
	GameManager.add_gold(gold_reward)
	GameManager.gain_exp(exp_reward)
	NotificationManager.show_item_acquired(
		"%s完成" % title if first_completion else "%s复训" % title,
		("师父留下的训练记录亮了起来。" if first_completion else "动作比上一次更干净。") \
			+ "\n+%d G  +%d EXP" % [gold_reward, exp_reward]
	)
	_refresh_training_progress()
	if first_completion:
		SaveSystem.save()

func _pulse_strike_target() -> void:
	if not is_instance_valid(_strike_target_root):
		return
	_strike_target_root.scale = Vector2.ONE
	_strike_target_root.modulate = Color(1.0, 0.88, 0.46, 1.0)
	var tween := create_tween()
	tween.tween_property(_strike_target_root, "scale", Vector2(1.28, 1.28), 0.08)
	tween.parallel().tween_property(_strike_target_root, "modulate", Color.WHITE, 0.16)
	tween.tween_property(_strike_target_root, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK)

func _refresh_training_progress() -> void:
	if GameManager.has_story_flag(_CONTROL_CHALLENGE_FLAG) \
			and GameManager.has_story_flag(_STRIKE_CHALLENGE_FLAG):
		GameManager.set_story_flag("training_room_mastered", true)
