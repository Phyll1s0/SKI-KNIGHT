extends "res://scripts/systems/BaseMap.gd"

const _MAP_VISUAL_HELPER := preload("res://scripts/systems/MapVisualHelper.gd")
const TrailArt := preload("res://scripts/systems/AlpineStructures.gd")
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
const _TRAINING_FIRST_GOLD := 4
const _TRAINING_FIRST_EXP := 60
const _TRAINING_REPEAT_EXP := 5
const _CONTROL_GATE_RULES: Array[Dictionary] = [
	{"position": Vector2(1340, 522), "size": Vector2(90, 125), "base": Vector2(1340, 561), "min": 0.0, "max": 1.0},
	{"position": Vector2(1572, 397), "size": Vector2(90, 125), "base": Vector2(1572, 436), "min": 0.10, "max": 0.74},
	{"position": Vector2(1990, 484), "size": Vector2(100, 135), "base": Vector2(1990, 529), "min": 0.38, "max": 0.90},
	{"position": Vector2(2370, 630), "size": Vector2(100, 180), "base": Vector2(2370, 688), "min": 0.28, "max": 0.80},
]

const Pennant := preload("res://scripts/systems/CoursePennant.gd")
var _pennants: Array[Pennant] = []
var _control_active: bool = false
var _control_stage: int = 0
var _control_elapsed: float = 0.0
var _control_reward_cooldown: float = 0.0
var _strike_reward_cooldown: float = 0.0
var _training_notice_cooldown: float = 0.0
var _strike_feedback_cooldown: float = 0.0
const PracticeBell := preload("res://scripts/systems/RescueBell.gd")
var _strike_target_root: PracticeBell


func _ready() -> void:
	$GroundLeft/Visual.polygon = $GroundLeft/Shape.polygon
	$PassRunout/Visual.polygon = $PassRunout/Shape.polygon
	$GorgeRecoveryGust/ColumnVisual.modulate.a = 0.66
	$SavePoint1/TrailProp.hide()
	$SavePointBellShelter/TrailProp.hide()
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
		"褪了色的回执上只有两行歪斜的字：「药已收到，孩子们都暖和过来了。请告诉驾橇的姐姐，今晚别在风口等灯。」\n墨水冻了。末班那格，老队长用铅笔头签的字，得把纸斜过来才看得见。",
		"背风邮沟 · 值班房", "回信", false)
	NotificationManager.show_item_acquired("末班回执", "窗后的人收下了邮袋。回信已收入日志。")

func _process(delta: float) -> void:
	super._process(delta)
	_frame_gorge_descent()
	_control_reward_cooldown = maxf(_control_reward_cooldown - delta, 0.0)
	_strike_reward_cooldown = maxf(_strike_reward_cooldown - delta, 0.0)
	_training_notice_cooldown = maxf(_training_notice_cooldown - delta, 0.0)
	_strike_feedback_cooldown = maxf(_strike_feedback_cooldown - delta, 0.0)
	if not _control_active:
		return
	var next: Dictionary = _CONTROL_GATE_RULES[_control_stage]
	_pennants[_control_stage].guide(_get_player_snowflow_ratio(), next.min, next.max)
	_control_elapsed += delta
	if _control_elapsed > _CONTROL_TIME_LIMIT:
		_fail_control_challenge("雪门已经暗下去，返回第一道门可以重新开始。")
	elif is_instance_valid(_player) and (_player.global_position.x < 1220.0 \
			or _player.position.x > next.position.x + next.size.x or _player._is_dead):
		for pennant in _pennants:
			pennant.reset()
		_control_active = false
		_control_stage = 0

func _frame_gorge_descent() -> void:
	if not is_instance_valid(_player): return
	# Reveal the ice beyond the blind crest, then let the skier catch up with
	# the camera. Preserve the upper ridge view when jumping onto it.
	var at := _player.position
	var crest := smoothstep(3890, 4160, at.x) * (1.0 - smoothstep(4310, 4720, at.x))
	var low_road := smoothstep(420, 575, at.y)
	var camera: Camera2D = _player.get_node("Camera2D")
	camera.position = Vector2(78, clampf(750 - at.y, 0, 120)) * crest * low_road

func get_rest_pacing_plan() -> Array[Dictionary]:
	return [
		{"from": "SavePoint1", "to": "SavePointBellShelter", "target_seconds": 115.0},
		{"from": "SavePointBellShelter", "to": "PostHouseRest", "target_seconds": 90.0},
	]

func _upgrade_training_snow_texture() -> void:
	_MAP_VISUAL_HELPER.add_snow_texture_to_collision_terrain(self, _TRAINING_SURFACE_TEXTURE, Vector2(0.90, 0.90), 0.075)
	_MAP_VISUAL_HELPER.apply_terrain_snow_profiles(self, Color("#d9f2ff"), 0.32)
	preload("res://scripts/systems/AlpineExposure.gd").install(self)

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
		Vector2(4932,656),Vector2(4970,688),Vector2(5008,715),Vector2(5036,730),
		Vector2(5051,735),Vector2(5060,735)])
	_carve_ridge(terrain,"InspectionRidge",west,bed,48)
	_carve_ridge(terrain,"EastGorgeRim",east,bed,43)
	var lookout := PackedVector2Array([Vector2(4240,362),Vector2(4300,346),
		Vector2(4410,346),Vector2(4470,345),Vector2(4520,330),
		Vector2(4580,320),Vector2(4650,322),Vector2(4710,333),Vector2(4740,343)])
	_carve_ridge(terrain,"MentorObservatoryShelf",lookout,west,47)
	_add_terrain_mass(terrain, "PostRoadSnowBed", PackedVector2Array([
		Vector2(5360, 680), Vector2(5500, 717), Vector2(5710, 790),
		Vector2(5860, 790), Vector2(6100, 861), Vector2(6270, 904),
		Vector2(6440, 904), Vector2(6610, 861), Vector2(6810, 849),
		Vector2(7000, 867), Vector2(7270, 809), Vector2(7414, 758),
		Vector2(7445, 748), Vector2(7537, 748), Vector2(7572, 738),
		Vector2(7670, 695), Vector2(7705, 686), Vector2(8040, 686),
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
	const Span := preload("res://scripts/systems/TrailUnderpass.gd")
	var rock := Span.TIMBER if id == "MentorObservatoryShelf" else Span.GRANITE
	Span.span(parent, rock, edge, bed, -5, id == "EastGorgeRim")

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
	_MAP_VISUAL_HELPER.add_region_foreground_set(
		world, "TrainingBellForegroundSet", _TRAINING_FOREGROUND_TEXTURE,
		[
			{"position": Vector2(397, 596), "scale": 0.44, "z_index": -2},
			{"position": Vector2(3720, 622), "scale": 0.48, "flip_h": true, "z_index": -2},
		],
		0, Rect2(0, 120, _ENTRY_VALLEY_RIGHT, 820), Color(0.92, 0.98, 1.0, 0.48)
	)
	TrailArt.place(world, "TrainingFlag", TrailArt.PENNANT, Vector2(1070,702), Vector2(84,103))
	TrailArt.place(world, "LookoutFrame", TrailArt.TRESTLE, Vector2(1680,435), Vector2(200,156), Color("#b2bfca"))
	world.draw.connect(_draw_spur.bind(world))
	var drift := Node2D.new()
	drift.name = "DriftAtEaves"
	drift.z_index = -4
	add_child(drift)
	drift.draw.connect(_powder.bind(drift))

func _powder(drift: Node2D) -> void:
	const Snow := preload("res://scripts/systems/Firn.gd")
	Snow.crest(drift,PackedVector2Array([Vector2(65,658),Vector2(96,657),Vector2(121,661),
		Vector2(153,670),Vector2(196,677),Vector2(220,681)]),29,Color("#b6ccdf"),true)
	Snow.crest(drift,PackedVector2Array([Vector2(319,681),Vector2(349,675),Vector2(374,668),
		Vector2(400,667),Vector2(432,675),Vector2(478,680)]),25,Color("#b8d0e6"),true)

func _draw_spur(world: Node2D) -> void:
	Section.draw_scree(world,PackedVector2Array([Vector2(4000,752),Vector2(4122,675),
		Vector2(4184,630),Vector2(4225,617),Vector2(4290,603),Vector2(4356,543),
		Vector2(4383,536),Vector2(4421,467),Vector2(4454,443),Vector2(4488,389),
		Vector2(4518,370),Vector2(4562,317),Vector2(4614,308),Vector2(4662,330),
		Vector2(4690,371),Vector2(4711,384),Vector2(4744,467),Vector2(4784,515),
		Vector2(4820,535),Vector2(4872,598),Vector2(4945,664),Vector2(5030,700),
		Vector2(5102,729),Vector2(5160,747)]),1160,Color("#a2baca"))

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
		var flag := Pennant.new()
		flag.z_as_relative = false
		flag.z_index = -1
		flag.name = "ControlGate%d" % gate_index
		flag.position = rule["base"]
		training.add_child(flag)
		_pennants.append(flag)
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
			"rect": Rect2(-580, -180, 1860, 1340),
			"camera": Rect2(-580, -180, 2340, 1180),
			"exits": [
				{"id":"yard_to_village","position":Vector2(-490,704),"direction":"left","target_room":"ending_village","kind":"portal","destination_scene":"res://scenes/maps/EndingVillage.tscn","destination_name":"山脚村庄"},
				_make_room_exit("yard_to_ridge", Vector2(1280, 580), "right", "training_ridge", "main"),
				_make_room_exit("yard_to_shed", Vector2(1230, 680), "right", "snow_shed", "branch"),
			],
		},
		{
			"id": "training_ridge",
			"name": "训练山脊",
			"landmark": "四道雪门与雪沟斩击靶",
			"challenge": "完成控速穿门与带速斩击",
			"challenge_flag": "training_room_mastered",
			"rect": Rect2(1280, -180, 1320, 1340),
			"camera": Rect2(790, -180, 2310, 1180),
			"exits": [
				_make_room_exit("ridge_to_yard", Vector2(1280, 580), "left", "training_yard", "main"),
				_make_room_exit("ridge_to_pass", Vector2(2600, 680), "right", "mountain_pass", "main"),
				_make_room_exit("crest_to_shed", Vector2(1680,407), "down", "snow_shed", "branch"),
				_make_room_exit("east_to_shed", Vector2(2160,680), "left", "snow_shed", "branch"),
			],
		},
		{
			"id":"snow_shed","name":"山腹防雪棚","landmark":"两盏油灯与屋脊透光的检修井",
			"challenge":"沿棚底穿山，或从两侧检修台跳回峰顶",
			"rect":Rect2(1230,420,930,484),"outline":$Mountain.shelter_outline(),"camera":Rect2(750,0,1890,960),
			"exits":[_make_room_exit("shed_to_west",Vector2(1230,680),"left","training_yard","branch"),
				_make_room_exit("shed_to_crest",Vector2(1680,443),"up","training_ridge","branch"),
				_make_room_exit("shed_to_east",Vector2(2160,680),"right","training_ridge","branch")]},
		{
			"id": "mountain_pass",
			"name": "山口营地",
			"landmark": "补给旗与背风存档石",
			"challenge": "整理状态后进入更大的山谷",
			"rect": Rect2(2600, -180, 440, 1340),
			"camera": Rect2(2110, -180, 1430, 1180),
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
			"camera": Rect2(2540, -180, 1580, 1180),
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
			"camera": Rect2(3120, -180, 1400, 1180),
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
			"camera": Rect2(3480, -180, 1510, 1180),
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
			"camera": Rect2(3810, -60, 1590, 1210),
			"exits": [
				_make_room_exit("gorge_to_hill", Vector2(4350, 650), "left", "bell_hill", "branch"),
				_make_room_exit("gorge_to_pass", Vector2(4900, 820), "right", "glacier_pass", "shortcut"),
				_make_room_exit("gorge_to_observatory", Vector2(4600, 551), "up", "mentor_observatory", "ability", "后空翻"),
			],
		},
		{
			"id": "mentor_observatory",
			"name": "师父瞭望台",
			"landmark": "高处旧测风仪与封存工具箱",
			"challenge": "获得后空翻后返回，连续两段起跳抵达高台",
			"challenge_flag": "hidden_cache_entry_observatory",
			"rect": Rect2(4230, -180, 620, 564),
			"camera": Rect2(3980, -180, 1280, 980),
			"exits": [
				_make_room_exit("observatory_to_gorge", Vector2(4600, 321), "down", "lift_gorge", "branch"),
			],
		},
		{
			"id": "glacier_pass",
			"name": "第一锁山口",
			"landmark": "合流雪线与指向旧邮路的锁门碑",
			"challenge": "顺旧邮路线寻找通往冰川的东站",
			"rect": Rect2(4900, -180, 460, 1340),
			"camera": Rect2(4080, -180, 1830, 1180),
			"exits": [
				_make_room_exit("pass_to_gorge", Vector2(4900, 820), "left", "lift_gorge", "shortcut"),
				_make_room_exit("pass_to_post", Vector2(5360, 680), "right", "post_cutting", "main"),
			],
		},
		{
			"id": "post_cutting", "name": "背风邮沟",
			"challenge_flag": "viaduct_mail_delivered",
			"landmark": "暖窗值班房与高架桥墩", "challenge": "沿雪沟抵达东站，或从绞盘旁搭乘升降台",
			"rect": Rect2(5360, 530, 2120, 630), "camera": Rect2(4850, -160, 3190, 1320),
			"exits": [
				_make_room_exit("post_to_pass", Vector2(5360, 680), "left", "glacier_pass", "main"),
				_make_room_exit("post_to_deck", Vector2(5735, 518), "up", "mail_viaduct", "branch"),
				make_room_exit("post_to_parcel", Vector2(6646, 842), "up", "mail_viaduct", "shortcut", "", "viaduct_last_mailbag"),
				_make_room_exit("post_to_east", Vector2(7480, 748), "right", "east_post", "main"),
			],
		},
		{
			"id": "mail_viaduct", "name": "悬空运邮桥",
			"landmark": "铁锈色桁架与末班邮车信号臂", "challenge": "越过断缝取回邮袋，沿东引桥滑回雪沟",
			"challenge_flag": "viaduct_last_mailbag",
			"rect": Rect2(5360, -180, 2120, 710), "camera": Rect2(4850, -180, 3190, 1240),
			"exits": [
				_make_room_exit("deck_to_post", Vector2(5735, 518), "down", "post_cutting", "branch"),
				make_room_exit("parcel_to_post", Vector2(6646, 336), "down", "post_cutting", "shortcut", "", "viaduct_last_mailbag"),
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
	preload("res://scripts/systems/LastPost.gd").new().build(self,definitions)
	setup_map_rooms(definitions)

func _setup_noncombat_interaction() -> void:
	ensure_world_interaction({
		"name": "RepairFirstLockRouteMarker",
		"id": "entry_route_marker_repaired",
		"position": Vector2(5050, 720),
		"display_name": "第一锁旧路标",
		"prompt": "扶正",
		"completion": "歪倒的箭头重新指向冰川入口，山口的主路现在更容易辨认。",
		"style": 0,
		"gold": 3,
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
	# Time the leading boot at the staff. The wider approach zone used
	# for missed gates must not sample a rider still releasing the brake.
	shape.size = Vector2(4.0, gate_size.y)
	collision.shape = shape
	area.add_child(collision)
	parent.add_child(area)
	area.body_entered.connect(_on_control_gate_body_entered.bind(gate_index))

func _create_strike_target(parent: Node2D) -> void:
	_strike_target_root = PracticeBell.new()
	_strike_target_root.name = "SnowflowStrikeTarget"
	# Seat the two uprights in the bank, with the bronze over the ski line.
	_strike_target_root.position = _STRIKE_TARGET_POSITION + Vector2(-18,34)
	_strike_target_root.scale = Vector2.ONE*0.82
	_strike_target_root.z_as_relative = false
	_strike_target_root.z_index = -1
	parent.add_child(_strike_target_root)

func _on_control_gate_body_entered(body: Node, gate_index: int) -> void:
	if body != _player or not is_instance_valid(_player) or _player.velocity.x <= 0.0:
		return
	if gate_index == 0:
		if _player.velocity.x <= 60.0:
			return
		for pennant in _pennants:
			pennant.reset()
		_pennants[0].cross_gate(true)
		_control_active = true
		_control_stage = 1
		_control_elapsed = 0.0
		if _training_notice_cooldown <= 0.0:
			_training_notice_cooldown = 5.0
			NotificationManager.record_entry(
				"控速穿门",
				"风穿过旧旗门，铃声比雪板先到。"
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
	_pennants[gate_index].cross_gate(true)
	if gate_index == _CONTROL_GATE_RULES.size() - 1:
		_complete_control_challenge()
	else:
		_control_stage += 1

func _get_player_snowflow_ratio() -> float:
	if not is_instance_valid(_player) or not _player.has_method("get_snowflow_ratio"):
		return 0.0
	return float(_player.call("get_snowflow_ratio"))

func _fail_control_challenge(reason: String) -> void:
	_pennants[_control_stage].cross_gate(false)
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
	if snowflow_ratio < SnowOathManager.get_snowflow_tier_one_ratio():
		if _strike_feedback_cooldown <= 0.0:
			_strike_feedback_cooldown = 1.8
			_pulse_strike_target(false)
			NotificationManager.record_entry(
				"斩击雪势不足",
				"旧铜铃只轻轻响了一下。"
			)
		return
	var first_completion := not GameManager.has_story_flag(_STRIKE_CHALLENGE_FLAG)
	if not first_completion and _strike_reward_cooldown > 0.0:
		return
	_pulse_strike_target()
	_award_training_completion(_STRIKE_CHALLENGE_FLAG, "带速斩击", first_completion)
	_strike_reward_cooldown = 12.0

func _award_training_completion(flag_name: String, title: String, first_completion: bool) -> void:
	var exp_reward := _TRAINING_FIRST_EXP if first_completion else _TRAINING_REPEAT_EXP
	if first_completion:
		GameManager.set_story_flag(flag_name, true)
		GameManager.add_gold(_TRAINING_FIRST_GOLD)
	GameManager.gain_exp(exp_reward)
	NotificationManager.show_item_acquired(
		"%s完成" % title if first_completion else "%s复训" % title,
		("师父留下的训练记录亮了起来。" if first_completion else "动作比上一次更干净。") \
			+ "\n" + ("+%d G  " % _TRAINING_FIRST_GOLD if first_completion else "") + "+%d EXP" % exp_reward
	)
	_refresh_training_progress()
	if first_completion:
		SaveSystem.save()

func _pulse_strike_target(strong := true) -> void:
	if not is_instance_valid(_strike_target_root): return
	var impulse := 0.56 if strong else 0.14
	_strike_target_root.strike(-impulse if _player.velocity.x < 0 else impulse)
	if strong: SoundManager.play_narrative_chime()

func _refresh_training_progress() -> void:
	if GameManager.has_story_flag(_CONTROL_CHALLENGE_FLAG) \
			and GameManager.has_story_flag(_STRIKE_CHALLENGE_FLAG):
		GameManager.set_story_flag("training_room_mastered", true)
