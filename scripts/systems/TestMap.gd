extends "res://scripts/systems/BaseMap.gd"

const _MAP_VISUAL_HELPER := preload("res://scripts/systems/MapVisualHelper.gd")
const TrailArt := preload("res://scripts/systems/AlpineStructures.gd")
const Section := preload("res://scripts/systems/RidgeContour.gd")
const _TRAINING_SURFACE_TEXTURE := "res://assets/generated/terrain/training_powder_surface.png"
const _REMOVED_SAVEPOINT_XS: Array[float] = [1200.0, 2630.0, 2860.0]
const _REMOVED_SAVEPOINT_TOLERANCE: float = 96.0
const _SAFE_RESPAWN_Y: float = 656.0
const _ENTRY_VALLEY_RIGHT: float = 5360.0
const _ENTRY_VALLEY_BOTTOM: float = 1160.0
const _CONTROL_CHALLENGE_FLAG := "training_control_gate_complete"
const _STRIKE_CHALLENGE_FLAG := "training_snowflow_strike_complete"
const _CONTROL_TIME_LIMIT := 15.0
const _STRIKE_HOOK := Vector2(2480, 653)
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
var _checked_speed := false
var _under_cloth := false
@onready var _lesson := preload("res://scripts/ui/SlopeLesson.gd").new()
var _missed_flag := -1
var _missed_note := ""
var _control_reward_cooldown: float = 0.0
var _strike_reward_cooldown: float = 0.0
var _strike_feedback_cooldown: float = 0.0
const PracticeBell := preload("res://scripts/patrol/ClimbBell.gd")
const BellSnowball := preload("res://scripts/systems/BellSnowball.gd")
const PracticeShot := preload("res://scenes/systems/BellSnowball.tscn")
var _strike_target_root: PracticeBell
var _practice_ball: BellSnowball
var _answered_bell := false


func _ready() -> void:
	preload("res://scripts/systems/SignalArch.gd").village_gate($VillageRoad)
	$GroundLeft/Visual.polygon = $GroundLeft/Shape.polygon
	$PassRunout/Visual.polygon = $PassRunout/Shape.polygon
	$GorgeRecoveryGust/ColumnVisual.modulate.a = 0.86
	$SavePoint1/TrailProp.hide()
	$SavePointBellShelter/TrailProp.hide()
	_correct_removed_savepoint2_respawn_if_needed()
	_build_entry_valley_extension()
	super._ready()
	_setup_map_rooms()
	const Traces := preload("res://scripts/systems/EarlyTracks.gd")
	Traces.install(self, Traces.Pass.POST)
	preload("res://scripts/systems/PawTrail.gd").first_snow(self)
	preload("res://scripts/patrol/SwallowPost.gd").departure(self)
	preload("res://scripts/patrol/DeerCrossing.gd").valley(self)
	preload("res://scripts/effects/PassingCrags.gd").foothills(self, $Player/Camera2D)
	# Settle on the actual entrance before the chapter fades in.
	_refresh_room_membership()
	$Player/Camera2D.reset_smoothing()
	$Player/Camera2D.force_update_scroll()
	_setup_noncombat_interaction()
	_upgrade_training_snow_texture()
	_lay_post_snow()
	_add_entry_valley_landmarks()
	_setup_training_challenges()
	add_child(_lesson)
	if not GameManager.is_room_discovered(scene_file_path, "bell_shelter") and not GameManager.has_story_flag("boss1_defeated"):
		var lesson := preload("res://scripts/ui/FirstBladeLesson.gd").new()
		lesson.foe = $Enemy5
		lesson.practice = _bell_cue
		add_child(lesson)
	$PostHouseRest.rested.connect(_deliver_last_post)

func _deliver_last_post() -> void:
	if not GameManager.has_story_flag("viaduct_last_mailbag") or GameManager.has_story_flag("viaduct_mail_delivered"):
		return
	GameManager.set_story_flag("viaduct_mail_delivered", true)
	StoryLogManager.record_entry("viaduct_last_delivery", "末班回执",
		"褪了色的回执上只有两行歪斜的字：「药已收到，孩子们都暖和过来了。请告诉驾橇的人，今晚别在风口等灯。」\n墨水冻了。末班那格，老队长用铅笔头签的字，得把纸斜过来才看得见。",
		"背风邮沟 · 值班房", "回信", false)
	const Folio := preload("res://scripts/ui/FieldFolio.gd")
	NotificationManager.show_item_acquired("末班回执", "窗后递来一张折好的回执。", "", Folio.icon(Folio.LETTER))

func _process(delta: float) -> void:
	super._process(delta)
	_frame_valley(delta)
	_control_reward_cooldown = maxf(_control_reward_cooldown - delta, 0.0)
	_strike_reward_cooldown = maxf(_strike_reward_cooldown - delta, 0.0)
	_strike_feedback_cooldown = maxf(_strike_feedback_cooldown - delta, 0.0)


# Sample braking on the snow, even if the next render misses the post.
func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_show_crossing()
	if not _control_active or not is_instance_valid(_player):
		return
	var next: Dictionary = _CONTROL_GATE_RULES[_control_stage]
	var distance: Vector2 = next.position - _player.position
	var speed := _get_player_snowflow_ratio()
	if distance.x > 138 or absf(distance.y) > next.size.y * 0.5 + 16 \
			or _player.velocity.x <= 0 or speed < next.min:
		_checked_speed = false
	elif _player._brake_held and speed <= next.max:
		# A correctly checked flag stays blue to the pole, even as the
		# eave pitches down again. A skier still has to cross the trigger.
		_checked_speed = true
	_pennants[_control_stage].guide(speed, next.min, 1.0 if _checked_speed else float(next.max))
	_control_elapsed += delta
	if _control_elapsed > _CONTROL_TIME_LIMIT:
		_fail_control_challenge("这趟超时了。回到屋檐第一面旗，沿屋顶再滑一趟。")
	elif _player.position.x < 1220.0 or distance.x < -next.size.x or _player._is_dead:
		for pennant in _pennants:
			pennant.reset()
		_reset_run()
	elif _under_cloth:
		if absf(distance.y) > next.size.y * 0.5 + 16 or _player.velocity.x <= 0:
			_reset_run()
		elif distance.x < -45:
			_fail_control_challenge("过旗太快。下坡时对准红旗，提前点刹让它变蓝。")
		elif speed <= next.max:
			_pass_flag(speed, next)


# One cue at a time. Keep it out of the winding gap while the skier
# is using the lift or passing under the deck.
func _show_crossing() -> void:
	if not is_instance_valid(_player) or not _player.is_on_floor() or _player._is_dead:
		return
	var x: float = _player.position.x
	if x < 1500 or x > 7480 or _player.velocity.x < -5: return
	var foot: Vector2 = _player.global_position + Vector2.DOWN * 24
	var bridge := $PostViaduct
	if _control_active and _control_stage >= 2 and not _checked_speed:
		var target := _pennants[_control_stage]
		if target.position.x - x < 294 and _get_player_snowflow_ratio() >= 0.61:
			_lesson.suggest(target, "brake", "点刹，让旗变蓝")
	elif x > 4910 and x < bridge.TAKEOFF.x + 116 and bridge.on_walk(foot):
		_lesson.fork(bridge.walk, "jump", "在邮灯旁向右长跳，上桥")
	elif bridge.on_brace(foot):
		_lesson.fork(bridge.brace, "jump", "到梁顶灯下，长跳上桥")
	elif x > 4710 and x < 5150 and foot.y > 539 and has_node("Turret2"):
		_lesson.suggest($Turret2, "jump", "跳过冰炮")
	elif x > 6590 and foot.y > 637:
		var patrol := get_node_or_null("PostRoadPatrol") as Node2D
		if patrol and x < patrol.position.x and not patrol._is_dead:
			_lesson.suggest(patrol, "jump", "上坡跳过松塔兽")


func _reset_run() -> void:
	_control_active = false
	_control_stage = 0
	_checked_speed = false
	_under_cloth = false

func _frame_valley(delta: float) -> void:
	if not is_instance_valid(_player): return
	# Reveal the ice beyond the blind crest, then let the skier catch up with
	# the camera. Preserve the upper ridge view when jumping onto it.
	var at := _player.position
	var crest := smoothstep(3800, 4120, at.x) * (1.0 - smoothstep(4250, 4730, at.x))
	# A short jump can run underneath the one-way ledge. Keep the
	# landing in frame until the skis actually rise above its lip.
	var low_road := smoothstep(478, 561, at.y)
	var camera: Camera2D = _player.get_node("Camera2D")
	# Let the first guard come into view before the brake cue. Build
	# the lead over the whole descent, so the skier never jumps sideways
	# as the crest drops away. Keep slow runs and the return centered.
	if at.x > 1610.0 and at.x < 3770.0:
		var guard := get_node_or_null("Enemy5")
		var lead := 0.0
		if is_instance_valid(guard) and not guard._is_dead:
			var approach := smoothstep(1610, 2740, at.x) * (1.0 - smoothstep(2820, 3540, at.x))
			lead = 132.0 * approach * smoothstep(110, 265, _player.velocity.x) * smoothstep(300, 475, at.y)
		var rate := 186.0 if _player.velocity.x < 360.0 and camera.position.x > lead else 58.0
		camera.position = Vector2(move_toward(camera.position.x, lead, rate * delta), 0.0)
		return
	var launch := smoothstep(4680, 5320, at.x) * (1.0 - smoothstep(5490, 6090, at.x))
	var sky := 1.0 - smoothstep(442, 552, at.y)
	var ahead := clampf(_player.velocity.x / 320.0, 0.0, 1.0)
	var target := Vector2(135, clampf(755 - at.y, 0, 133)) * crest * low_road
	target.x += 143.0 * launch * sky * ahead
	# The two approaches converge here. Frame the uphill roller early,
	# without dragging the camera off the bridge or ahead at a standstill.
	var lower := smoothstep(588, 756, at.y)
	var bend := smoothstep(6150, 6740, at.x) * (1.0 - smoothstep(7060, 7540, at.x))
	target.x += 154.0 * bend * lower * ahead
	camera.position.x = move_toward(camera.position.x, target.x, delta * 237.0)
	camera.position.y = target.y

func get_rest_pacing_plan() -> Array[Dictionary]:
	return [
		{"from": "SavePoint1", "to": "SavePointBellShelter", "target_seconds": 115.0},
		{"from": "SavePointBellShelter", "to": "PostHouseRest", "target_seconds": 90.0},
	]

func _upgrade_training_snow_texture() -> void:
	_MAP_VISUAL_HELPER.add_snow_texture_to_collision_terrain(self, _TRAINING_SURFACE_TEXTURE, Vector2(0.90, 0.90), 0.075)
	_MAP_VISUAL_HELPER.apply_terrain_snow_profiles(self, Color("#d9f2ff"), 0.32)
	preload("res://scripts/systems/AlpineExposure.gd").install(self)

func _lay_post_snow() -> void:
	const Patch := preload("res://scripts/patrol/SnowPatch.gd")
	# The low trough catches a missed roof jump. Neither the gate course
	# directly above it nor the wide turn at the pass picks up the drift.
	var trough := PackedVector2Array($Mountain.LOW)
	Patch.place(self, _player, trough, 1980, 360, Patch.POWDER).z_index = -1
	var bridge := $PostViaduct/EastApproach
	var ramp: PackedVector2Array = $PostViaduct.transform * bridge.transform * bridge.profile
	Patch.place(self, _player, ramp, 7370, 370, Patch.TRACK, true).z_index = -1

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
			Vector2(3670, 720),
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
	# Put the pennant on the far side, clear of the rime and its takeoff.
	var draft := $GorgeRecoveryGust
	var staff: float = draft.position.x + draft.column_size.x * 0.38
	draft.mark_launch(to_global(Vector2(staff, Section.height_at(bed,staff))))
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
		# Keep a run-in after the arch so a landing and a jump are two separate inputs.
		Vector2(6970, 865), Vector2(7060, 858), Vector2(7138, 855),
		Vector2(7250, 845), Vector2(7330, 812), Vector2(7400, 768),
		Vector2(7445, 748), Vector2(7537, 748), Vector2(7572, 738),
		Vector2(7670, 695), Vector2(7705, 686), Vector2(8040, 686),
	]), _ENTRY_VALLEY_BOTTOM, Color(0.36, 0.51, 0.62))
	$PostViaduct.bridge_gorge(terrain, lookout[-1], east, bed)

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
	var flurries := Node2D.new()
	flurries.name = "TrainingBellForegroundSet"
	world.add_child(flurries)
	_MAP_VISUAL_HELPER.add_region_particles(flurries, 0, Rect2(0, 120, _ENTRY_VALLEY_RIGHT, 820),
		Color(0.92, 0.98, 1.0, 0.48))
	TrailArt.place(world, "TrainingFlag", TrailArt.PENNANT, Vector2(1070,702), Vector2(84,103))
	TrailArt.place(world, "LookoutFrame", TrailArt.TRESTLE, Vector2(1680,435), Vector2(200,156), Color("#b2bfca"))
	# A continuous stone shoulder ties both shelves to the bottom of the gorge.
	var spur := Sprite2D.new()
	spur.name = "OverlookSpur"
	spur.texture = preload("res://assets/generated/foregrounds/overlook_spur.webp")
	spur.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	spur.position = Vector2(4548, 598)
	spur.scale = Vector2(0.77, 0.78)
	spur.self_modulate = Color("#b6c9dd")
	world.add_child(spur)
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

func _correct_removed_savepoint2_respawn_if_needed() -> void:
	if not GameManager.respawn_scene.is_empty() and GameManager.respawn_scene != scene_file_path:
		return
	if not _is_removed_savepoint2_respawn(GameManager.respawn_position):
		return
	_relocate_camp(_get_safe_respawn_after_removed_savepoint2())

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
	_refresh_training_progress()

func _setup_map_rooms() -> void:
	if has_node("MapRooms"):
		return
	var definitions: Array[Dictionary] = [
		{
			"id": "training_yard",
			"name": "旧试板坪",
			"landmark": "雪坡风铃与红旗",
			"rect": Rect2(-580, -180, 1860, 1340),
			"camera": Rect2(-580, -180, 2340, 1180),
			"exits": [
				{"id":"yard_to_village","position":$VillageRoad.position,"direction":"left","target_room":"ending_village","kind":"portal","destination_scene":"res://scenes/maps/EndingVillage.tscn","destination_name":"山脚村庄"},
				_make_room_exit("yard_to_ridge", Vector2(1280, 580), "right", "training_ridge", "main"),
				_make_room_exit("yard_to_shed", Vector2(1230, 680), "right", "snow_shed", "branch"),
			],
		},
		{
			"id": "training_ridge",
			"name": "试雪山脊",
			"landmark": "四道雪门与雪沟试剑靶",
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
			"rect":Rect2(1230,420,930,484),"outline":$Mountain.shelter_outline(),"camera":Rect2(750,0,1890,960),
			"exits":[_make_room_exit("shed_to_west",Vector2(1230,680),"left","training_yard","branch"),
				_make_room_exit("shed_to_crest",Vector2(1680,443),"up","training_ridge","branch"),
				_make_room_exit("shed_to_east",Vector2(2160,680),"right","training_ridge","branch")]},
		{
			"id": "mountain_pass",
			"name": "山口营地",
			"landmark": "药箱旗与背风营火石",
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
			"rect": Rect2(3040, -180, 580, 1340),
			"camera": Rect2(2540, -180, 1580, 1180),
			"exits": [
				_make_room_exit("cedar_to_pass", Vector2(3040, 680), "left", "mountain_pass", "main"),
				_make_room_exit("cedar_to_shelter", Vector2(3620, 720), "right", "bell_shelter", "main"),
			],
		},
		{
			"id": "bell_shelter",
			"name": "风铃雪棚",
			"landmark": "旧钟架、药箱与背风营火石",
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
			"landmark": "斜坡钟脊与高低岔路",
			"rect": Rect2(4000, -180, 230, 1340),
			"camera": Rect2(3480, -180, 1510, 1180),
			"exits": [
				_make_room_exit("hill_to_shelter", Vector2(4000, 720), "left", "bell_shelter", "main"),
				_make_room_exit("hill_to_gorge", Vector2(4230, 605), "right", "lift_gorge", "branch"),
			],
		},
		{
			"id": "lift_gorge",
			"name": "旧索沟",
			"landmark": "测风台下的雪脊与两脊之间的风口",
			"challenge_flag": "hidden_cache_entry_valley_upper",
			"rect": Rect2(4230, 360, 670, 800),
			"camera": Rect2(3810, -60, 1590, 1210),
			"exits": [
				_make_room_exit("gorge_to_hill", Vector2(4230, 605), "left", "bell_hill", "branch"),
				_make_room_exit("gorge_to_pass", Vector2(4900, 820), "right", "glacier_pass", "shortcut"),
				_make_room_exit("gorge_to_observatory", Vector2(4600, 551), "up", "mentor_observatory", "ability", "后空翻"),
			],
		},
		{
			"id": "mentor_observatory",
			"name": "师父瞭望台",
			"landmark": "高处旧测风仪与封存工具箱",
			"challenge_flag": "hidden_cache_entry_observatory",
			"rect": Rect2(4230, -180, 670, 564),
			"camera": Rect2(3980, -180, 1280, 980),
			"exits": [
				_make_room_exit("observatory_to_pass", Vector2(4900, 390), "right", "glacier_pass", "branch"),
				_make_room_exit("observatory_to_gorge", Vector2(4600, 321), "down", "lift_gorge", "branch"),
			],
		},
		{
			"id": "glacier_pass",
			"name": "第一锁山口",
			"landmark": "合流雪线与指向旧邮路的锁门碑",
			"rect": Rect2(4900, -180, 460, 1340),
			"camera": Rect2(4080, -180, 1830, 1180),
			"exits": [
				_make_room_exit("pass_to_observatory", Vector2(4900, 390), "left", "mentor_observatory", "branch"),
				_make_room_exit("pass_to_walk", Vector2(5360, 450), "right", "mail_viaduct", "branch"),
				_make_room_exit("pass_to_gorge", Vector2(4900, 820), "left", "lift_gorge", "shortcut"),
				_make_room_exit("pass_to_post", Vector2(5360, 680), "right", "post_cutting", "main"),
			],
		},
		{
			"id": "post_cutting", "name": "背风邮沟",
			"challenge_flag": "viaduct_mail_delivered",
			"landmark": "暖窗值班房与高架桥墩",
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
			"landmark": "铁锈色桁架与末班邮车信号臂",
			"challenge_flag": "viaduct_last_mailbag",
			"rect": Rect2(5360, -180, 2120, 710), "camera": Rect2(4850, -180, 3190, 1240),
			"exits": [
				_make_room_exit("deck_to_pass", Vector2(5360, 450), "left", "glacier_pass", "branch"),
				_make_room_exit("deck_to_post", Vector2(5735, 518), "down", "post_cutting", "branch"),
				make_room_exit("parcel_to_post", Vector2(6646, 336), "down", "post_cutting", "shortcut", "", "viaduct_last_mailbag"),
				_make_room_exit("deck_to_east", Vector2(7480, 515), "right", "east_post", "branch"),
			],
		},
		{
			"id": "east_post", "name": "冰川东邮站",
			"landmark": "入雪的木引桥与冰川界门",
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
		"prompt": "扶正路标",
		"completion": "路牌立住了。",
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
	_strike_target_root.practice = true
	_strike_target_root.rider = _player
	_strike_target_root.reach = 2740.0 - _STRIKE_HOOK.x
	_strike_target_root.name = "SnowflowStrikeTarget"
	_strike_target_root.position = _STRIKE_HOOK
	_strike_target_root.z_as_relative = false
	_strike_target_root.z_index = -1
	parent.add_child(_strike_target_root)
	if is_instance_valid(_player):
		_player.attack_area.area_entered.connect(_on_blade_contact)

func _on_control_gate_body_entered(body: Node, gate_index: int) -> void:
	if body != _player or not is_instance_valid(_player) or _player.velocity.x <= 0.0:
		return
	if gate_index == 0:
		if _player.velocity.x <= 60.0:
			return
		for pennant in _pennants:
			pennant.reset()
		_reset_run()
		_missed_flag = -1
		_pennants[0].cross_gate(true)
		if not GameManager.has_story_flag("first_silk_seen"):
			GameManager.set_story_flag("first_silk_seen")
			$HUD.show_echo("下坡和出棚时各点一次刹车。四面旗都变蓝，就成了。", "师父的批注")
		_control_active = true
		_control_stage = 1
		_control_elapsed = 0.0
		return
	if not _control_active or gate_index != _control_stage:
		return
	var ratio := _get_player_snowflow_ratio()
	var rule: Dictionary = _CONTROL_GATE_RULES[gate_index]
	# If already braking at the pole, allow the skier to finish the
	# check under the cloth. A late press beyond the flag cannot score.
	if ratio > rule.max and not _checked_speed and _player._brake_held:
		_under_cloth = true
		return
	_pass_flag(ratio, rule)


func _pass_flag(ratio: float, rule: Dictionary) -> void:
	if ratio < rule.min:
		_fail_control_challenge("过旗太慢。松开刹车往前滑，旗子变蓝时穿过。")
		return
	if ratio > rule.max and not _checked_speed:
		_fail_control_challenge("过旗太快。下坡时对准红旗，提前点刹让它变蓝。")
		return
	_pennants[_control_stage].cross_gate(true)
	_checked_speed = false
	_under_cloth = false
	if _control_stage == _CONTROL_GATE_RULES.size() - 1:
		_complete_control_challenge()
	else:
		_control_stage += 1

func _get_player_snowflow_ratio() -> float:
	if not is_instance_valid(_player) or not _player.has_method("get_snowflow_ratio"):
		return 0.0
	return float(_player.call("get_snowflow_ratio"))

func _fail_control_challenge(note: String) -> void:
	_pennants[_control_stage].cross_gate(false)
	_missed_flag = _control_stage
	_missed_note = note
	_reset_run()


func control_flag(foot: Vector2) -> Dictionary:
	# The downhill flag is visible from both decks. During a run the
	# actual next flag and its live cloth replace that general landmark.
	var post := _pennants[2]
	var note := "从屋顶第一面红旗起跑。下坡点刹，让四面旗变蓝，能拿回锋纹。"
	var action := "brake"
	if _control_active:
		post = _pennants[_control_stage]
		if post.trim == Pennant.Trim.SLACK:
			note = "旗子垂下来了。松刹车向右滑，等它变蓝时穿过去。"
			action = "move_right"
		elif post.trim == Pennant.Trim.OPEN:
			note = "旗子蓝了，顺势穿过去。屋顶下坡和出棚时各点一次刹车。"
			action = ""
		else:
			note = "红旗绷紧，速度太快。点刹让它变蓝，在旗杆旁滑过。"
	elif _missed_flag >= 0 and absf(foot.x - _pennants[_missed_flag].position.x) < 650:
		post = _pennants[_missed_flag]
		note = _missed_note
	elif GameManager.has_story_flag(_CONTROL_CHALLENGE_FLAG):
		note = "已经拿到回锋纹。在营地装上，转身更快。"
		action = ""
	return {"at":post.global_position, "frame":post.cloth_frame(), "tip":note, "action":action}


func _complete_control_challenge() -> void:
	_reset_run()
	var first_completion := not GameManager.has_story_flag(_CONTROL_CHALLENGE_FLAG)
	if not first_completion and _control_reward_cooldown > 0.0:
		return
	_award_training_completion(_CONTROL_CHALLENGE_FLAG, first_completion)
	_control_reward_cooldown = 4.0

func _bell_cue() -> String:
	if not _player._brake_held or not _player.is_on_floor() or absf(_player.velocity.x) > 45.0:
		return ""
	# Show one choice at a time. After a successful riposte the next
	# practice shot teaches a spring, even when turning away from the bell.
	if _answered_bell and _player._frost_edge and _player._can_spring():
		var steer := Input.get_axis("move_left", "move_right")
		if absf(steer) < 0.5:
			steer = _player.global_position.x - _STRIKE_HOOK.x
		return "spring_left" if steer < 0.0 else "spring_right"
	if not _player.can_land_cut(_strike_target_root.bronze, INF):
		return ""
	if _player._frost_edge:
		return "riposte"
	if is_instance_valid(_practice_ball) and _practice_ball.incoming():
		return "return"
	return "ring" if _strike_feedback_cooldown <= 0.0 else ""


func _on_blade_contact(area: Area2D) -> void:
	if area != _strike_target_root.bronze or not _player.attack_area.monitoring: return
	if (area.global_position.x - _player.global_position.x) * _player._strike_facing < 0.0: return
	if _player._riposte and _player._strike_flow() < SnowOathManager.get_snowflow_tier_one_ratio():
		_answered_bell = true
		_pulse_strike_target()
		SoundManager.play_home_bell(true)
		return
	if _player._strike_flow() < SnowOathManager.get_snowflow_tier_one_ratio() or _strike_reward_cooldown > 0.0:
		if _strike_feedback_cooldown <= 0.0:
			_strike_feedback_cooldown = 1.8
			_pulse_strike_target(false)
			SoundManager.play_home_bell(false)
			if _player.is_on_floor() and absf(_player.velocity.x) < _player.walk_speed:
				var axis := Vector2(_player._strike_facing, 0).rotated(_player.attack_area.global_rotation)
				_toss_snow.call_deferred(_player.global_position, axis)
		return
	var first_completion := not GameManager.has_story_flag(_STRIKE_CHALLENGE_FLAG)
	_pulse_strike_target()
	_strike_target_root.carry()
	_award_training_completion(_STRIKE_CHALLENGE_FLAG, first_completion)
	_strike_reward_cooldown = 12.0

func _toss_snow(skier: Vector2, axis: Vector2) -> void:
	_practice_ball = PracticeShot.instantiate()
	add_child(_practice_ball)
	_practice_ball.toss(_STRIKE_HOOK + Vector2.DOWN * 40, skier, axis)


func _award_training_completion(flag_name: String, first_completion: bool) -> void:
	var exp_reward := _TRAINING_FIRST_EXP if first_completion else _TRAINING_REPEAT_EXP
	if first_completion:
		GameManager.set_story_flag(flag_name, true)
		GameManager.add_gold(_TRAINING_FIRST_GOLD)
	GameManager.gain_exp(exp_reward)
	if flag_name == _STRIKE_CHALLENGE_FLAG:
		SoundManager.play_home_bell(true)
	else:
		SoundManager.play_narrative_chime()
	_refresh_training_progress()
	if first_completion:
		SaveSystem.save()

func _pulse_strike_target(strong := true) -> void:
	if not is_instance_valid(_strike_target_root): return
	var impulse := 0.56 if strong else 0.14
	_strike_target_root.strike(impulse * _player._strike_facing)

func _refresh_training_progress() -> void:
	if GameManager.has_story_flag(_CONTROL_CHALLENGE_FLAG) \
			and GameManager.has_story_flag(_STRIKE_CHALLENGE_FLAG):
		GameManager.set_story_flag("training_room_mastered", true)
