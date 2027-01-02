extends "res://scripts/systems/BaseMap.gd"
# 冰川迷宫 — 三段冰区，摩擦力递减，多分叉路径

const _MAP_VISUAL_HELPER := preload("res://scripts/systems/MapVisualHelper.gd")
const _RETURN_LAMP := preload("res://scripts/systems/ReturnLamp.gd")
const _GLACIER_SURFACE_TEXTURE := "res://assets/generated/terrain/glacier_cracked_surface.png"
const _GLACIER_FOREGROUND_TEXTURE := "res://assets/generated/foregrounds/glacier_crystal_foreground.png"

const _BOSS1_INTRO_QUOTE := "旧颈环内侧刻着它的职衔：岚爪，第一锁巡雪者。\n我伸出从前被它叼破的袖口。颈环上的白霜又厚了一层。"
const _BOSS1_DEFEAT_QUOTE := "颈环上的霜壳落了一地。岚爪闻了闻我的袖口，松开了药橇的牵绳。\n它把绳结推到我板刃前，朝风里刨了两下。"
const _BOSS1_DEFEATED_FLAG := "boss1_defeated"
const _BOSS1_INTRO_SEEN_FLAG := "boss1_intro_seen"
const _BOSS1_IDENTITY_ENTRY_ID := "boss_identity_first_lock"
const _SPEED_ROUTE_COMPLETE_FLAG := "glacier_speed_route_complete"
const _SPEED_ROUTE_TIME_LIMIT := 12.0
const _SPEED_ROUTE_FIRST_GOLD := 8
const _SPEED_ROUTE_FIRST_EXP := 70
const _SPEED_ROUTE_REPEAT_EXP := 6
const _READABLE_CAMERA_BOTTOM := 1120
const _READABLE_PIT_DEATH_Y := 1240.0
const _DISABLED_CAVE_BRANCH_NODES: Array[String] = [
	"WallLeftExt",
	"WallRightExt",
	"CaveFloor",
	"CaveIcePatch",
	"CaveIceSpikeTrap",
	"CavePlatA",
	"CavePlatB",
	"CaveExitA",
	"CavePlatC",
	"CavePlatD",
	"CaveShelf",
	"CaveShelfR",
	"CrackedBridgeA",
	"CrackedBridgeB",
]
const _REDUCED_PLATFORM_NODES: Array[String] = [
	"IcePillar1",
	"IcePillar2",
	"IcePillar3",
	"RecoveryLedgeB",
]

@onready var _boss1: Node2D = $IceLynxBoss
@onready var _portal_to_blizzard: Area2D = $PortalToBlizzard
@onready var _portal_collision: CollisionShape2D = $PortalToBlizzard/CollisionShape2D
const VAULT := Rect2(2460,-5160,1280,720)
const Gallery := preload("res://scripts/systems/HaulGallery.gd")
const OUTER_DOOR := Gallery.VAULT_MOUTH
const INNER_DOOR := Vector2(2580,-4600)
var _outside_zoom := Vector2.ONE
var _return_door: Area2D

const ReturnPennant := preload("res://scripts/systems/CoursePennant.gd")
var _relay: Array[ReturnPennant] = []
var _post_reset := 0.0

var _speed_route_active: bool = false
var _speed_route_stage: int = 0
var _speed_route_elapsed: float = 0.0
var _speed_route_repeat_cooldown: float = 0.0

func _ready() -> void:
	migrate_removed_rest_respawn(
		[Vector2(1510.0, 860.0)],
		["SavePoint1", "SavePoint3"]
	)
	_simplify_glacier_play_space()
	# Old right-camp saves may be below the new moraine. Leave upper-route saves alone.
	if GameManager.respawn_scene == scene_file_path and GameManager.respawn_position.x >= 2700.0 and GameManager.respawn_position.x <= 2830.0 and GameManager.respawn_position.y > $SavePoint3.position.y:
		_relocate_camp($SavePoint3.position)
	_add_glacier_archive_geometry()
	super._ready()
	const Patch := preload("res://scripts/patrol/SnowPatch.gd")
	var bed: PackedVector2Array = $GlacierMoraine/Col.polygon.slice(0, -2)
	_player.ski_friction = 190.0
	Patch.place($GlacierMoraine, _player, bed, 2965, 170, Patch.ICE).z_index = -1
	$EastCirque.fit_bench(_player)
	preload("res://scripts/systems/PawTrail.gd").basin($EastCirque, _player)
	var flume: PackedVector2Array = $Weighhouse/WestFlume.transform * $Weighhouse/WestFlume.profile
	# Ice the raised chute between the landing and the brake, not the
	# beacon road directly below it where beginners need to dodge spikes.
	Patch.place(self, _player, $Weighhouse.transform * flume, 840, 360, Patch.ICE, true).z_index = -1
	preload("res://scripts/patrol/ClimbBell.gd").hang($Weighhouse, _player, flume, 541, 2, 640)
	_setup_glacier_rooms()
	const Traces := preload("res://scripts/systems/EarlyTracks.gd")
	Traces.install(self, Traces.Pass.CAMP)
	_setup_noncombat_interaction()
	GameManager.story_flag_changed.connect(_watch_clasp)
	_upgrade_map_readability()
	preload("res://scripts/systems/AlpineExposure.gd").install(self)
	_dress_first_lock(bed)
	var skeleton := preload("res://scripts/effects/PassingCrags.gd").moraine(self, $Player/Camera2D)
	preload("res://scripts/patrol/FossilRun.gd").wake($EastCirque, _player, skeleton)
	preload("res://scripts/patrol/CharRun.gd").first_sight(self, _player, bed)
	_setup_route_choices()
	_build_lock_vault()
	_configure_boss1_flow()
	preload("res://scripts/systems/PassWatch.gd").fit(self, Vector2($LockShutter.position.x - 85, 652), _BOSS1_DEFEATED_FLAG)

func _dress_first_lock(moraine: PackedVector2Array) -> void:
	const Art := preload("res://scripts/systems/AlpineStructures.gd")
	const Patrol := preload("res://scripts/systems/PatrolChest.gd")
	Patrol.standard(self, Vector2(2117, 274), 132.0)
	Patrol.standard(self, Vector2(3153, 803), 97.0)
	# Tie the archive above the patrol path into the same recessed spur.
	Art.place(self,"ArchiveSpur",Art.CRAG,Vector2(2416,843),Vector2(583,744),Color("#7f9bb5"),-11)
	Art.place(self,"ArchiveWestPier",Art.STONE_PIER,Vector2(2310,278),Vector2(98,161),Color("#9eb7cd"),-7)
	var hall := $FirstLockGateVisual
	hall.z_index = -6
	const Span := preload("res://scripts/systems/TrailUnderpass.gd")
	# The hoist and the three patrol steps share one timber frame. Keep
	# the brace below the lips so the gaps read differently from snow.
	var stair := PackedVector2Array()
	for step: StaticBody2D in [$HighStepA, $HighStepB, $HighStepC]:
		var half: Vector2 = step.get_node("Col").shape.size * 0.5
		stair.append(step.position - half + Vector2(12, 1))
		stair.append(step.position + Vector2(half.x - 18, 1 - half.y))
	var approach: PackedVector2Array = $Weighhouse/WestFlume.transform * $Weighhouse/WestFlume.profile
	Span.span(self, Span.TRESTLE, stair, approach, -7)
	var walk := PackedVector2Array([Vector2(1008,270), Vector2(1472,270)])
	var foot := Span.first_bank(walk, approach, $Weighhouse/CatchBed.transform * $Weighhouse/CatchBed.profile)
	Span.span(self, Span.TIMBER, walk, foot, -9)
	var flume := $Weighhouse/EastFlume
	var bed: PackedVector2Array = Transform2D(0, flume.position) * flume.profile
	# Follow the same arch as the skiable bank under the archive gun.
	var west: PackedVector2Array = $HighExitStepA.transform * $HighExitStepA.profile
	var east: PackedVector2Array = $HighExitStepB.transform * $HighExitStepB.profile
	var roof := PackedVector2Array([west[0], west[4], west[-2], east[1], east[-1]])
	Span.span(self, Span.GRANITE, roof, bed, -8)
	Span.span(hall, Span.MASONRY, PackedVector2Array([Vector2(-245,44),Vector2(245,44)]),
		PackedVector2Array([Vector2(-245,322),Vector2(245,322)]), -2)
	Art.place(hall,"WatchStandard",Art.STAR,Vector2(8,-158),Vector2(103,121))
	for x in [-163,0,163]:
		Art.place(hall,"Vault%d"%x,Art.LOCK_ARCH,Vector2(x,50),Vector2(188,221),
			Color("#9eb8d5") if x==0 else Color("#819cbd"))
	# Keep both capitals at the vault; bury the full width of each plinth
	# below the snow. The west pier stands above a dip in the lower piste.
	const Contour := preload("res://scripts/systems/RidgeContour.gd")
	const WIDTH := 246.0
	for x in [-187, 184]:
		var left: float = hall.position.x + x - WIDTH * 0.5
		var floor_y := maxf(Contour.height_at(moraine, left), Contour.height_at(moraine, left + WIDTH))
		for point in moraine:
			if point.x > left and point.x < left + WIDTH:
				floor_y = maxf(floor_y, point.y)
		var foot_y: float = floor_y + 16.0 - hall.position.y
		Art.place(hall, "Footing%d" % x, Art.STONE_PIER, Vector2(x, foot_y),
				Vector2(WIDTH, foot_y - 34.0), Color("#8ba1ba"), -1)
	var gate := $LockShutter
	Art.place(self,"FirstPassArch",Art.LOCK_ARCH,Vector2(gate.position.x,652),Vector2(204,244),Color("#acbdd2"),-5)
	var visual: Polygon2D = gate.get_node("Visual")
	visual.self_modulate = Color.TRANSPARENT
	for skin in gate.get_children():
		if String(skin.name).ends_with("SurfaceSnow"): skin.hide()
	var size: Vector2 = gate.get_node("Col").shape.size
	Art.place(gate,"StarSeal",Art.STAR,Vector2(-18,26),Vector2(65,74),Color("#fff2b5"),2)
	Art.place(visual,"SealedGrille",Art.GRILLE,Vector2(0,102),
		Vector2(size.x+63, size.y))

func _process(delta: float) -> void:
	super._process(delta)
	_update_speed_route(delta)

func get_rest_pacing_plan() -> Array[Dictionary]:
	return [
		{"from": "SavePoint1", "to": "SavePoint3", "target_seconds": 135.0},
		{"from": "SavePoint3", "to": "BivouacRest", "target_seconds": 100.0},
	]

func _watch_clasp(flag: String, active: bool) -> void:
	const Relics := preload("res://scripts/systems/TrailRelics.gd")
	if active and flag == Relics.CLASP_FLAG and not GameManager.has_story_flag(Relics.MATCH_FLAG):
		var goods: Array = Relics.GOODS[flag]
		NotificationManager.show_item_acquired(goods[1], goods[2], "", Relics.icon(goods[0]))

func _setup_noncombat_interaction() -> void:
	ensure_world_interaction({
		"name": "LightMeltCampBeacon",
		"id": "glacier_melt_beacon_lit",
		"position": Vector2(824, 812),
		"display_name": "融冰营地烽火",
		"prompt": "点燃烽火，融掉冰刺",
		"completion": "谷底的冰刺融了，左边的升降台也能用了。",
		"style": 1,
		"heal_ratio": 0.12,
	})

func _build_lock_vault() -> void:
	const Door := preload("res://scenes/systems/RescueDoor.tscn")
	var vault := Node2D.new()
	vault.name = "FirstVault"
	vault.position = VAULT.position
	add_child(vault)
	var backdrop := Sprite2D.new()
	backdrop.texture = preload("res://assets/generated/backgrounds/first_vault.webp")
	backdrop.position = Vector2(640,356)
	backdrop.scale = Vector2(1392,788)/backdrop.texture.get_size()
	backdrop.z_index = -8
	vault.add_child(backdrop)
	for block: Rect2 in [Rect2(-40,560,1360,360), Rect2(-40,-80,48,640), Rect2(1272,-80,48,640)]:
		var body := StaticBody2D.new()
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = block.size
		col.shape = shape
		col.position = block.get_center()
		body.add_child(col)
		vault.add_child(body)
	vault.z_index = -1
	vault.draw.connect(_draw_vault_floor.bind(vault))
	for inside in [false,true]:
		var door = Door.instantiate()
		door.name = "VaultReturn" if inside else "VaultMouth"
		door.position = INNER_DOOR if inside else OUTER_DOOR
		door.into_wall = true
		door.keeper_index = 0
		door.passage_verb = "出洞" if inside else "迎战"
		door.rider = _player
		add_child(door)
		if inside:
			door.mouth.scale *= 0.80
			_return_door = door
			door.other = $VaultMouth
			$VaultMouth.other = door
	register_court("star_vault",_BOSS1_DEFEATED_FLAG,OUTER_DOOR)

func _draw_vault_floor(canvas: Node2D) -> void:
	var stone := preload("res://assets/generated/terrain/firn_section.webp")
	canvas.draw_texture_rect(stone,Rect2(-80,560,1440,485),false,Color("#96c3e6"))
	preload("res://scripts/systems/Firn.gd").crest(canvas,PackedVector2Array([Vector2(-80,560),Vector2(1360,560)]),55)

func _refresh_room_membership() -> void:
	if is_instance_valid(_player) and _player.aboard_balloon:
		var sky_camera: Camera2D = _player.get_node("Camera2D")
		sky_camera.limit_left = 5840
		sky_camera.limit_top = -1540
		sky_camera.limit_right = 11440
		sky_camera.limit_bottom = 1160
		return
	var previous := _active_map_room_id
	super._refresh_room_membership()
	if previous == _active_map_room_id or not is_instance_valid(_player): return
	var camera: Camera2D = _player.get_node("Camera2D")
	if _active_map_room_id == "star_vault":
		_outside_zoom = camera.zoom
		camera.zoom = Vector2.ONE
		if not GameManager.has_story_flag(_BOSS1_DEFEATED_FLAG) and is_instance_valid(_boss1):
			_boss1.begin_duel(_player)
			_show_boss1_intro_once.call_deferred()
	elif previous == "star_vault":
		camera.zoom = _outside_zoom

func _configure_boss1_flow() -> void:
	if GameManager.has_story_flag(_BOSS1_DEFEATED_FLAG):
		if is_instance_valid(_boss1):
			_boss1.queue_free()
		_set_blizzard_portal_unlocked(true)
		return
	_set_blizzard_portal_unlocked(false)
	if is_instance_valid(_boss1) and _boss1.has_signal("defeated"):
		_boss1.defeated.connect(_on_boss1_defeated, CONNECT_ONE_SHOT)
		var lesson := preload("res://scripts/ui/FirstBladeLesson.gd").new()
		lesson.foe = _boss1
		add_child(lesson)

func _set_blizzard_portal_unlocked(is_unlocked: bool) -> void:
	_return_door.visible = is_unlocked
	_return_door.set("rider",_player if is_unlocked else null)
	$LockShutter/Col.set_deferred("disabled", is_unlocked)
	$LockShutter.visible = not is_unlocked
	$VaultMouth.passage_verb = "入洞" if is_unlocked else "迎战"
	$VaultMouth._refresh()
	if not is_instance_valid(_portal_to_blizzard):
		return
	_portal_to_blizzard.set_deferred("monitoring", is_unlocked)
	_portal_to_blizzard.set_deferred("monitorable", is_unlocked)
	if is_instance_valid(_portal_collision):
		_portal_collision.set_deferred("disabled", not is_unlocked)
	_portal_to_blizzard.get_node("TrailProp").set_barred(not is_unlocked)

func _on_boss1_defeated() -> void:
	GameManager.set_story_flag(_BOSS1_DEFEATED_FLAG, true)
	_set_blizzard_portal_unlocked(true)
	var ending := _BOSS1_DEFEAT_QUOTE
	var echo := "它松了口。药橇的牵绳落在我脚边。"
	if GameManager.has_story_flag(StoryLogManager.LENS_FLAG):
		echo = "白霜簌簌落下。岚爪低头嗅了嗅拼成整星的旧回执，松开了药橇牵绳。"
		ending = echo + "\n绳结里缠着一缕师父的银线。冰窟尽头，两道熟悉的雪痕正稳稳滑进风里。"
	StoryLogManager.add_postscript(_BOSS1_IDENTITY_ENTRY_ID, ending)
	$HUD.keeper_farewell(echo, "岚爪")
	SaveSystem.save()

func _show_boss1_intro_once() -> void:
	_record_boss1_identity()
	if GameManager.has_story_flag(_BOSS1_INTRO_SEEN_FLAG):
		return
	GameManager.set_story_flag(_BOSS1_INTRO_SEEN_FLAG, true)
	$HUD.show_echo("第一锁巡雪者 · 爪痕下的起跑线", "岚爪")
	if is_instance_valid(_boss1) and _boss1.has_method("play_narrative_intro_pose"):
		_boss1.play_narrative_intro_pose()

func _record_boss1_identity() -> void:
	StoryLogManager.record_entry(
		_BOSS1_IDENTITY_ENTRY_ID,
		"巡雪的岚爪",
		"它在蓝冰上伏低身躯，刨出三道旧巡山痕——那是当年骑士团校速的起跑线。" + "\n\n" + _BOSS1_INTRO_QUOTE,
		"星霜冰窟",
		"守锁者身份"
	)

func _simplify_glacier_play_space() -> void:
	camera_limit_bottom = _READABLE_CAMERA_BOTTOM
	pit_death_y = _READABLE_PIT_DEATH_Y
	if GameManager.respawn_scene == scene_file_path and GameManager.respawn_position.y > _READABLE_CAMERA_BOTTOM:
		# Preserve the eastern fire if its saved snowline sank just out of view.
		var camp := GameManager.respawn_position
		if is_equal_approx(camp.x, $BivouacRest.position.x) and camp.y - $BivouacRest.position.y <= 196:
			_relocate_camp($BivouacRest.position)
		else:
			_relocate_camp($SavePoint1.position)
	for node_name in _DISABLED_CAVE_BRANCH_NODES:
		_disable_optional_node(node_name)
	for node_name in _REDUCED_PLATFORM_NODES:
		_disable_optional_node(node_name)
	_move_optional_node("SavePoint3", Vector2(2820.0, 812.0))

func _disable_optional_node(node_name: String) -> void:
	var node := get_node_or_null(NodePath(node_name))
	if node == null:
		return
	if node.is_in_group("enemy"):
		node.remove_from_group("enemy")
	node.process_mode = Node.PROCESS_MODE_DISABLED
	if node is CanvasItem:
		(node as CanvasItem).visible = false
	if node is CollisionObject2D:
		var collision_object := node as CollisionObject2D
		collision_object.collision_layer = 0
		collision_object.collision_mask = 0
	if node is Area2D:
		var area := node as Area2D
		area.monitoring = false
		area.monitorable = false
	for child in node.find_children("*", "CollisionShape2D", true, false):
		var collision := child as CollisionShape2D
		if collision != null:
			collision.disabled = true

func _move_optional_node(node_name: String, node_position: Vector2) -> void:
	var node := get_node_or_null(NodePath(node_name)) as Node2D
	if node != null:
		node.position = node_position

func _upgrade_map_readability() -> void:
	_add_glacier_mountain_world()
	_add_glacier_route_landmarks()
	_MAP_VISUAL_HELPER.apply_snow_covered_collision_terrain(
		self,
		_GLACIER_SURFACE_TEXTURE,
		Vector2(0.76, 0.76),
		0.085,
		Color(0.84, 0.96, 1.0, 0.98),
		0.50,
		30.0
	)
	_add_route_guides()

func _add_glacier_mountain_world() -> void:
	if has_node("GeneratedGlacierWorld"):
		return
	var world := Node2D.new()
	world.name = "GeneratedGlacierWorld"
	world.z_index = -22
	add_child(world)
	_MAP_VISUAL_HELPER.add_region_foreground_set(
		world,
		"GlacierCrystalForegroundSet",
		_GLACIER_FOREGROUND_TEXTURE,
		[
			{"position": Vector2(3020, 570), "scale": 0.40, "z_index": -2},
		],
		1,
		Rect2(0, 80, 3400, 930),
		Color(0.50, 0.92, 1.0, 0.52)
	)


	for spire in [
		["IceSpireD", Vector2(2860, 910), 70.0, 205.0],
	]:
		_MAP_VISUAL_HELPER.add_ice_spire(
			world,
			String(spire[0]),
			spire[1],
			float(spire[2]),
			float(spire[3]),
			Color(0.48, 0.76, 0.96, 0.22),
			-12
		)

	_MAP_VISUAL_HELPER.add_snow_drift(world, "LowerValleySnowfieldA", Vector2(520, 922), 940.0, 82.0, Color(0.88, 0.97, 1.0, 0.22), -10)
	_MAP_VISUAL_HELPER.add_snow_drift(world, "LowerValleySnowfieldB", Vector2(1760, 922), 1120.0, 78.0, Color(0.88, 0.97, 1.0, 0.20), -10)
	_MAP_VISUAL_HELPER.add_snow_drift(world, "ForegroundSnowVeil", Vector2(1740, 930), 3700.0, 96.0, Color(0.92, 0.99, 1.0, 0.18), -9)
	_MAP_VISUAL_HELPER.add_snow_drift(world, "BossPeakSnowfield", Vector2(3060, 212), 620.0, 64.0, Color(0.86, 0.96, 1.0, 0.18), -10)
	_MAP_VISUAL_HELPER.add_wind_streaks(world, "ColdMistStreaks", 3400.0, 140.0, 840.0, 24, Vector2(110.0, -26.0), Color(0.76, 0.92, 1.0, 0.08), -8)

func _add_glacier_route_landmarks() -> void:
	if has_node("GeneratedGlacierLandmarks"):
		return
	var landmarks := Node2D.new()
	landmarks.name = "GeneratedGlacierLandmarks"
	landmarks.z_index = -4
	add_child(landmarks)

	for cluster in [
		["BossCrystals", Vector2(2980, 180), 0.60],
	]:
		_MAP_VISUAL_HELPER.add_crystal_cluster(
			landmarks,
			String(cluster[0]),
			cluster[1],
			float(cluster[2]),
			Color(0.58, 0.86, 1.0, 0.30),
			-3
		)

	_MAP_VISUAL_HELPER.add_route_arch(
		landmarks,
		"FirstLockApproachArch",
		Vector2(2868, 212),
		176.0,
		156.0,
		Color(0.36, 0.52, 0.72, 0.46),
		-4
	)
	for cairn in [
		["SafeCairnA", Vector2(250, 850)],
		["SafeCairnB", Vector2(1510, 850)],
		["SafeCairnC", Vector2(2740, 826)],
	]:
		_MAP_VISUAL_HELPER.add_small_cairn(
			landmarks,
			String(cairn[0]),
			cairn[1],
			Color(0.64, 0.75, 0.86, 0.92),
			-1
		)

func _add_route_guides() -> void:
	if has_node("RouteGuides"):
		return
	var guides := Node2D.new()
	guides.name = "RouteGuides"
	guides.z_index = -1
	add_child(guides)

	for at in [Vector2(1160, 835), Vector2(2040, 835), Vector2(2770, 794)]:
		var lamp := _RETURN_LAMP.new()
		lamp.station = 1
		lamp.position = at
		lamp.z_index = 4
		guides.add_child(lamp)
	for entry in [[Vector2(2875,578),1], [Vector2(1180,270),2]]:
		var sign := preload("res://scripts/systems/AlpineTrailSign.gd").new()
		sign.position = entry[0]
		sign.kind = entry[1]
		if sign.kind == 1:
			sign.scale.x = -1
		sign.z_index = 4
		guides.add_child(sign)
	_MAP_VISUAL_HELPER.add_route_line(
		guides,
		"ArchiveReturnRoute",
		PackedVector2Array([
			Vector2(2360, 260),
			Vector2(2390, 170),
			Vector2(2410, 70),
		]),
		Color(0.78, 0.62, 1.0, 0.34),
		2.0
	)
	_MAP_VISUAL_HELPER.add_route_arch(
		guides,
		"ArchiveSealArch",
		Vector2(2410, 70),
		176.0,
		126.0,
		Color(0.40, 0.48, 0.70, 0.62),
		2
	)

func _add_glacier_archive_geometry() -> void:
	if has_node("SealedIceArchiveShelf"):
		return
	var surface := PackedVector2Array([
		Vector2(2260, 82),
		Vector2(2360, 68),
		Vector2(2480, 70),
		Vector2(2580, 84),
	])
	var polygon := PackedVector2Array(surface)
	polygon.append(Vector2(2580, 136))
	polygon.append(Vector2(2260, 136))
	var body := StaticBody2D.new()
	body.name = "SealedIceArchiveShelf"
	add_child(body)
	var collision := CollisionPolygon2D.new()
	collision.name = "Collision"
	# The archive is out of normal jump range. Leave the patrol jump below
	# it unobstructed; hitting the decorative ice keel used to kill the arc.
	collision.one_way_collision = true
	collision.polygon = polygon
	body.add_child(collision)
	var visual := Polygon2D.new()
	visual.name = "Visual"
	visual.polygon = polygon
	visual.color = Color(0.45, 0.62, 0.78, 1.0)
	visual.z_index = -1
	body.add_child(visual)

func _flume_outline(chute: StaticBody2D, bounds: Rect2) -> PackedVector2Array:
	var bank: PackedVector2Array = chute.global_transform * chute.profile
	const Ridge := preload("res://scripts/systems/RidgeContour.gd")
	var floor_line := PackedVector2Array([bounds.position, Vector2(bounds.end.x, bounds.position.y),
			Vector2(bounds.end.x, Ridge.height_at(bank, bounds.end.x) + 10)])
	for i in range(bank.size() - 1, -1, -1):
		if bank[i].x >= bounds.end.x or bank[i].x <= bounds.position.x: continue
		floor_line.append(bank[i] + Vector2.DOWN * 10)
	floor_line.append(Vector2(bounds.position.x, Ridge.height_at(bank, bounds.position.x) + 10))
	return floor_line

func _setup_glacier_rooms() -> void:
	var definitions: Array[Dictionary] = [
		{
			"id": "melt_camp",
			"name": "融冰营地",
			"landmark": "入口碑、驮橇行商与第一处暖火",
			"rect": Rect2(0, -180, 900, 1340),
			"camera": Rect2(0, -180, 1420, 1180),
			"exits": [
				make_room_exit("camp_to_training", Vector2(40, 840), "left", "training_map", "portal"),
				make_room_exit("camp_to_tongues", Vector2(900, 810), "right", "three_ice_tongues", "main"),
				make_room_exit("camp_to_flume", Vector2(306,775), "up", "weigh_west_flume", "branch"),
			],
		},
		{
			"id": "three_ice_tongues",
			"name": "三段冰舌",
			"landmark": "三段越滑越快的蓝冰与远处的运药秤盘",
			"challenge_flag": "glacier_speed_route_complete",
			"rect": Rect2(900, 360, 1800, 800),
			"camera": Rect2(380, 120, 2830, 1040),
			"exits": [
				make_room_exit("tongues_to_camp", Vector2(900, 810), "left", "melt_camp", "main"),
				make_room_exit("tongues_to_gallery", Vector2(980, 360), "up", "nightwatch_gallery", "branch"),
				make_room_exit("tongues_to_scales", Vector2(1798,778), "up", "glacier_weighhouse", "branch"),
				make_room_exit("tongues_to_melt_ledge",$Weighhouse/MeltwaterLedge.position + Vector2(10, -2),"up","weigh_east_flume","branch"),
				make_room_exit("tongues_to_antechamber", Vector2(2700, 840), "right", "first_lock_antechamber", "main"),
			],
		},
		{
			"id": "nightwatch_gallery",
			"name": "旧巡山廊",
			"landmark": "蓝线高路、巡山手记与廊上巡哨",
			"challenge_flag": "glacier_high_route_patrol_cache",
			"rect": Rect2(800, -180, 2060, 540),
			"camera": Rect2(300, -180, 3090, 960),
			"exits": [
				make_room_exit("gallery_to_tongues", Vector2(980, 360), "down", "three_ice_tongues", "branch"),
				make_room_exit("gallery_to_sorting", Vector2(1550,272), "down", "weigh_sorting_loft", "branch"),
				make_room_exit("gallery_to_archive", Vector2(2220, 270), "up", "sealed_ice_archive", "ability", "后空翻"),
				make_room_exit("gallery_to_lynx", Vector2(2860, 180), "right", "lynx_lock_room", "main"),
			],
		},
		{
			"id": "first_lock_antechamber",
			"name": "霜锁前阶",
			"landmark": "背风营地与上山缆车",
			"rect": Rect2(2700, 360, 700, 800),
			"camera": Rect2(2300, 120, 1830, 1040),
			"exits": [
				make_room_exit("antechamber_to_tongues", Vector2(2700, 840), "left", "three_ice_tongues", "main"),
				make_room_exit("workshop_to_flume", Vector2(3240,778), "left", "weigh_east_flume", "branch"),
				make_room_exit("workshop_to_cirque", Vector2(3400,710), "right", "cirque_mouth", "main"),
				make_room_exit("antechamber_to_lynx", Vector2(3030, 360), "up", "lynx_lock_room", "shortcut"),
			],
		},
		{
			"id": "lynx_lock_room",
			"name": "风廊换索台",
			"landmark": "八芒星下的旧门廊",
			"rect": Rect2(2860, -180, 540, 540),
			"camera": Rect2(2360, -180, 1590, 940),
			"exits": [
				make_room_exit("lynx_to_gallery", Vector2(2860, 180), "left", "nightwatch_gallery", "main"),
				make_room_exit("lynx_to_antechamber", Vector2(3030, 360), "down", "first_lock_antechamber", "shortcut"),
				make_room_exit("lynx_to_divide", Vector2(3380, 166), "right", "cirque_lock_spur", "main"),
			],
		},
		{
			"id":"star_vault", "name":"星霜冰窟", "rect":VAULT, "camera":VAULT,
			"landmark":"结霜的巡雪者徽记", "challenge_flag":"boss1_defeated",
			"exits":[make_room_exit("vault_to_haul",INNER_DOOR,"down",Gallery.VESTIBULE,"boss","","boss1_defeated").merged({"passage_peer":OUTER_DOOR})],
		},
		{
			"id": "sealed_ice_archive",
			"name": "封冰档案室",
			"landmark": "第一锁测绘台与冻结巡夜档案",
			"challenge_flag": "hidden_cache_glacier_archive",
			"rect": Rect2(2200, -180, 420, 264),
			"camera": Rect2(1800, -180, 1220, 880),
			"exits": [
				make_room_exit("archive_to_gallery", Vector2(2270, 81), "down", "nightwatch_gallery", "branch"),
			],
		},
	]
	var flume_camera := Rect2(200,55,3070,1030)
	# Flying under the west flume and falling off the suspended scale
	# must leave the deck above unexplored, even in midair.
	var east := Rect2(1825, 360, 1340, 363)
	var west := Rect2(275, 548, 995, 253)
	definitions.append_array([
		{"id":"weigh_west_flume","name":"西引雪槽","landmark":"钉在桥墩上的运药木槽",
			"rect":west,"outline":_flume_outline($Weighhouse/WestFlume, west),"camera":flume_camera,"exits":[
				make_room_exit("flume_to_camp",Vector2(306,775),"left","melt_camp","branch"),
				make_room_exit("flume_to_scales",Vector2(1262,620),"down","glacier_weighhouse","branch"),
				make_room_exit("west_over_weighbridge",Vector2(1270,582),"right","weigh_east_flume","shortcut","","glacier_weighbridge_lowered")]},
		{"id":"glacier_weighhouse","name":"运药秤房","landmark":"双叶秤桥和悬在梁上的大表盘",
			"challenge_flag":"glacier_weighbridge_lowered","rect":Rect2(1270,295,555,467),"camera":flume_camera,"exits":[
				make_room_exit("scales_to_west",Vector2(1270,620),"left","weigh_west_flume","branch"),
				make_room_exit("scales_to_east",Vector2(1825,565),"right","weigh_east_flume","main"),
				make_room_exit("scales_to_snow",Vector2(1798,778),"down","three_ice_tongues","branch"),
				make_room_exit("scales_to_sorting",Vector2(1665,391),"up","weigh_sorting_loft","branch")]},
		{"id":"weigh_sorting_loft","name":"秤盘夹楼","landmark":"旧药柜与压在秤盘背后的交班簿",
			"rect":Rect2(1462,302,224,94),"camera":flume_camera,"exits":[
				make_room_exit("sorting_to_scales",Vector2(1665,391),"down","glacier_weighhouse","branch"),
				make_room_exit("sorting_to_gallery",Vector2(1550,302),"up","nightwatch_gallery","branch")]},
		{"id":"weigh_east_flume","name":"东送橇道","landmark":"通向卸货坡的冰槽",
			# A jump over the scout stays on the flume, below the patrol gallery.
			"rect":east,"outline":_flume_outline($Weighhouse/EastFlume, east),"camera":flume_camera,"exits":[
				make_room_exit("east_to_scales",Vector2(1825,565),"left","glacier_weighhouse","main"),
				make_room_exit("east_over_weighbridge",Vector2(1630,582),"left","weigh_west_flume","shortcut","","glacier_weighbridge_lowered"),
				make_room_exit("flume_to_melt_ledge",Vector2(2412,590),"down","three_ice_tongues","branch"),
				make_room_exit("flume_to_workshop",Vector2(3240,778),"down","first_lock_antechamber","branch")]},
	])
	$EastCirque.append_rooms(self, definitions)
	Gallery.new().build(self,definitions,INNER_DOOR)
	setup_map_rooms(definitions)

func _setup_route_choices() -> void:
	if has_node("RouteTrials"):
		return
	var trials := Node2D.new()
	trials.name = "RouteTrials"
	add_child(trials)
	var posts: Array[Vector2] = $Weighhouse.return_route()
	for i in posts.size():
		var flag := ReturnPennant.new()
		flag.position = posts[i]
		flag.scale = Vector2(-0.87, 0.87)
		flag.z_index = -1
		flag.name = ["EastPost","BridgePost","CampPost"][i]
		trials.add_child(flag)
		_relay.append(flag)
		# Put the sensing line on the pole, not a ski length before it.
		var gate := Area2D.new()
		gate.name = ["SpeedRouteStart","SpeedRouteMiddle","SpeedRouteFinish"][i]
		gate.position = posts[i] + Vector2.UP * 34.0
		gate.collision_layer = 0
		gate.collision_mask = 2
		var collision := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(8, 80)
		collision.shape = shape
		gate.add_child(collision)
		trials.add_child(gate)
		gate.body_entered.connect(_on_speed_route_checkpoint.bind(i))
	_reset_return_flags()

func _reset_return_flags() -> void:
	var complete := GameManager.has_story_flag(_SPEED_ROUTE_COMPLETE_FLAG)
	for flag in _relay:
		if complete:
			if flag.trim != ReturnPennant.Trim.TAKEN: flag.cross_gate(true)
		else:
			flag.reset()
	_post_reset = 0.0

func _on_speed_route_checkpoint(body: Node, checkpoint_index: int) -> void:
	if body != _player or not is_instance_valid(_player):
		return
	var ratio := _get_player_snowflow_ratio()
	match checkpoint_index:
		0:
			if _player.velocity.x >= -80.0 or not GameManager.has_story_flag("glacier_weighbridge_lowered"):
				return
			_speed_route_active = true
			_post_reset = 0.0
			_relay[0].cross_gate(true)
			_relay[1].reset()
			_relay[2].reset()
			_speed_route_stage = 1
			_speed_route_elapsed = 0.0
		1:
			if not _speed_route_active or _speed_route_stage != 1:
				return
			if ratio < 0.35:
				_fail_speed_route()
				return
			_relay[1].cross_gate(true)
			_speed_route_stage = 2
		2:
			if not _speed_route_active or _speed_route_stage != 2:
				return
			if ratio < 0.32:
				_fail_speed_route()
				return
			_complete_speed_route()

func _update_speed_route(delta: float) -> void:
	var available := $Weighhouse.has_node("LatchedDeck")
	for i in _relay.size():
		_relay[i].visible = available
	if _post_reset > 0.0:
		_post_reset -= delta
		if _post_reset <= 0: _reset_return_flags()
	_speed_route_repeat_cooldown = maxf(_speed_route_repeat_cooldown - delta, 0.0)
	if not _speed_route_active:
		return
	if is_instance_valid(_player) and _speed_route_stage in [1, 2]:
		_relay[_speed_route_stage].guide(_get_player_snowflow_ratio() if _player.velocity.x < 0 else 0.0,
			0.35 if _speed_route_stage == 1 else 0.32, 2.0)
	_speed_route_elapsed += delta
	if _speed_route_elapsed > _SPEED_ROUTE_TIME_LIMIT:
		_fail_speed_route()
	elif is_instance_valid(_player) and _player.global_position.x > 3080.0:
		_speed_route_active = false
		_speed_route_stage = 0
		_reset_return_flags()

func _get_player_snowflow_ratio() -> float:
	if not is_instance_valid(_player) or not _player.has_method("get_snowflow_ratio"):
		return 0.0
	return float(_player.call("get_snowflow_ratio"))

func _fail_speed_route() -> void:
	_relay[_speed_route_stage].cross_gate(false)
	_post_reset = 1.35
	_speed_route_active = false
	_speed_route_stage = 0

func _complete_speed_route() -> void:
	_relay[2].cross_gate(true)
	_speed_route_active = false
	_speed_route_stage = 0
	var first_completion := not GameManager.has_story_flag(_SPEED_ROUTE_COMPLETE_FLAG)
	if not first_completion and _speed_route_repeat_cooldown > 0.0:
		return
	var exp_reward := _SPEED_ROUTE_FIRST_EXP if first_completion else _SPEED_ROUTE_REPEAT_EXP
	if first_completion:
		GameManager.set_story_flag(_SPEED_ROUTE_COMPLETE_FLAG, true)
		GameManager.add_gold(_SPEED_ROUTE_FIRST_GOLD)
	GameManager.gain_exp(exp_reward)
	_speed_route_repeat_cooldown = 6.0
	SoundManager.play_narrative_chime()
	if first_completion:
		SaveSystem.save()
