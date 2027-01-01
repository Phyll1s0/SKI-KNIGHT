extends "res://scripts/systems/BaseMap.gd"
# 地下冰窟 — 极暗区域，深处有雪崩巨人（掉落卡宾技能）
# 主灯鼓励停板辨路；高级雪镜在移动时也能扩大视野。

const _MAP_VISUAL_HELPER := preload("res://scripts/systems/MapVisualHelper.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Fields := preload("res://scripts/systems/UpperSnowfields.gd")
const Patch := Fields.Patch
const _MINER := preload("res://scenes/enemies/CinderMole.tscn")
const _CAVE_DARK_SURFACE := "res://assets/generated/terrain/cave_dark_labyrinth_surface.png"
const _CAVE_FOREGROUND_TEXTURE := "res://assets/generated/foregrounds/ice_cave_lantern_foreground.png"
const _MAP_WIDTH := 4600.0
const VISIBILITY_DARK_COLOR := Color(0.05, 0.08, 0.15, 1.0)  # 背景极暗色调
const _BOSS3_DEFEATED_FLAG := "boss3_defeated"
const _BOSS3_INTRO_SEEN_FLAG := "boss3_intro_seen"
const _BOSS3_INTRO_QUOTE := "抹开铆牌上的炉灰。奥尔玛，第三锁搬链者。\n胸炉一亮，绞鼓就收紧一圈。重锤还没落地，我的板底已经在颤。"
const _BOSS3_DEFEAT_QUOTE := "肩甲上的霜裂开了。铁链落进新凿的石槽，槽边一深一浅，是师父的板痕。\n奥尔玛直起腰。横梁没动。"
const _BOSS3_IDENTITY_ENTRY_ID := "boss_identity_third_lock"
const _DARK_AMBUSH_FLAG := "ice_cave_dark_ambush_complete"
const _CHAIN_MEMORY_CACHE_FLAG := "hidden_cache_chain_memory"
const _LANES := preload("res://scripts/systems/EnemyCombatRules.gd")
const Veil := preload("res://scripts/effects/CaveVeil.gd")
const Sluice := preload("res://scripts/systems/MineSluice.gd")
const _DARK_AMBUSH_LAYOUT_NAME := "GeneratedDarkAmbush"
const _DARK_AMBUSH_LEFT_GATE := "DarkAmbushLeftGate"
const _DARK_AMBUSH_RIGHT_GATE := "DarkAmbushRightGate"
const _DARK_AMBUSH_TRIGGER := "DarkAmbushTrigger"

@onready var _boss3: Node2D = $AvalancheGiantBoss
@onready var _portal_to_peak: Area2D = $PortalToPeak
@onready var _portal_collision: CollisionShape2D = $PortalToPeak/CollisionShape2D

var _glint := preload("res://scripts/effects/MineGlint.gd").new()
var _darkness_layer: Veil
var _darkness_material: ShaderMaterial = null
var _lamp_focus := 0.0
var _lamp_memory := 0.0
var _relay_cars: Array[Node2D] = []
var _sluices: Array[Sluice] = []
var _dark_ambush_active := false
var _dark_ambush_remaining := 0
var _dark_ambush_persist_on_complete := true

func _ready() -> void:
	migrate_removed_rest_respawn(
		[Vector2(1760, 1026), Vector2(3300, 646)], ["SavePoint3", "SavePoint4"], 82.0
	)
	_upgrade_map_readability()
	add_child(preload("res://scripts/systems/ChainArchive.gd").new())
	Span.below_floor(self, "FloorMidB", 1080)
	Span.below_floor(self, "ChainMemoryFloor", 780, true)
	Span.below_floor(self, "FloorMidC", 1080)
	_connect_mine_shelter()
	var bed := PackedVector2Array(preload("res://scripts/systems/ChainFoundry.gd").BED)
	var return_shelf := Span.slab_edge(self, "FloorMidD")
	Span.span(self, Span.ICE, return_shelf, bed, -6, true)
	# In the open hoist the flat underside is seen at eye level on both rides.
	var lip := Transform2D(0.0,Vector2.DOWN * 9.0)
	var toe := Transform2D(0.0,Vector2.DOWN * 94.0)
	Span.span(self, Span.FRINGE, lip * return_shelf, toe * return_shelf, -1, true)
	_hang_ice($FloorDeepA/Col, $SlopeDeep1R/Col, 108.0)
	_hang_ice($FloorDeepB/Col, $SlopeDeepSteepR/Col, 85.0, true)
	# The east face starts across the open lift shaft. The icicles stop at
	# the shaft rather than drawing a false bridge to the opposite bank.
	var bank: CollisionShape2D = $SlopeDeep2L/Col
	var bounds := bank.shape.get_rect()
	var edge := to_local(bank.to_global(Vector2(bounds.position.x,bounds.end.y)))
	var join := Span.slab_edge(self,"FloorDeepB")[0]
	var seam := PackedVector2Array([edge,join-Vector2(33,0),join+Vector2(27,34)])
	Span.span(self, Span.FRINGE, Transform2D(0.0,Vector2.UP*38)*seam,
		Transform2D(0.0,Vector2.DOWN*48)*seam, -1)
	const Art := preload("res://scripts/systems/AlpineStructures.gd")
	var lip_ice := Art.place(self,"InspectionRime",Art.SERAC,edge+Vector2(19,32),
		Vector2(63,bounds.size.y+29),Color("#96c5de"),-1)
	lip_ice.flip_v = true
	preload("res://scripts/systems/IceworksSection.gd").install_backdrop(self)
	add_child(preload("res://scenes/maps/UnderIceWorks.tscn").instantiate())
	add_child(preload("res://scenes/maps/ChainFoundry.tscn").instantiate())
	_relay_cars.assign([$UnderIceWorks/WestCounterweight, $UnderIceWorks/EastSkip,
		$ChainFoundry/EchoHoist, $ChainFoundry/ChimeSkip])
	super._ready()
	const Bell := preload("res://scripts/patrol/ClimbBell.gd")
	for walk in [$UnderIceWorks/InspectionGallery, $UnderIceWorks/EastGallery]:
		var span: PackedVector2Array = walk.transform * walk.profile
		var bell := Bell.hang($UnderIceWorks, _player, span, 1370 if walk == $UnderIceWorks/InspectionGallery else 2570, 4, 750)
		bell.z_index = 1
	_setup_cave_rooms()
	const Traces := preload("res://scripts/systems/EarlyTracks.gd")
	Traces.install(self, Traces.Pass.WELL)
	_setup_noncombat_interaction()
	preload("res://scripts/systems/AlpineExposure.gd").install(self)
	_lay_cave_snow()
	_ensure_dark_ambush_layout()
	_configure_dark_ambush()
	_configure_boss3_flow()
	_ensure_cave_darkness_overlay()

func _lay_cave_snow() -> void:
	var snow := Fields.new(_player)
	# Leave a braking shoulder before the open melt shaft, and keep the
	# ambush floor underneath and the letter on the far bank dry.
	var seam := Fields.profile($SlopeDeepEntry)
	seam.append_array(Fields.profile($FloorUpper).slice(1))
	snow.cover(self, seam, 900, 1120, Patch.ICE)
	var shelf := Span.slab_edge(self, "FloorMidC")
	shelf.append_array(Fields.profile($CoreBridge).slice(1))
	# The cage lands on the shelf. The rail begins after its apron.
	snow.cover(self, shelf, 2610, 3010, Patch.TRACK, true)
	# The convex banks meet FloorDeepB at the two ends of its exposed flat.
	var trough := _bank_edge($SlopeDeep2L/Col)
	trough.append_array(_bank_edge($SlopeDeepSteepR/Col))
	snow.cover(self, trough, 2490, 3050, Patch.ICE)

	# Two wet hollows, separated by the prism door, the spring and the
	# counterweight landing. The upper inspection walk stays out of the water.
	var river := PackedVector2Array($UnderIceWorks.BED)
	var bank_end: Vector2 = $UnderIceWorks.to_local($SpillwayBank.to_global($SpillwayBank.profile[-1]))
	snow.cover($UnderIceWorks, river, bank_end.x, 1190, Patch.SLUSH, false, 0)
	snow.cover($UnderIceWorks, river, 2360, 2820, Patch.SLUSH, false, 0)
	snow.cover($UnderIceWorks, Fields.profile($UnderIceWorks/InspectionGallery),
		1120, 1880, Patch.TRACK, true, 0)
	var cast := PackedVector2Array($ChainFoundry.BED)
	snow.cover($ChainFoundry, cast, 3650, 5270, Patch.TRACK)
	# Let the return rail release before the drop to the die bed.
	snow.haul($ChainFoundry/ServiceWalk, 150)
	snow.cover($ChainFoundry, cast, 7030, 7660, Patch.ICE)

	# The eastern drain lies beyond the basket. Its floor draws its own
	# snow at z=0, unlike the suspended listening platforms above it.
	var passage := $RescuePassage
	snow.cover(passage, passage.floor_line, 1330, 2450, Patch.SLUSH, false, 0)
	var well := $MountainWell
	# Let the skis dry on the level shoulder before turning back up the falls.
	snow.cover(well, PackedVector2Array(well.route.ledges[0]), 1120, 1330, Patch.SLUSH, true)
	# A drift on the steep end catches the turn above the archive.
	snow.cover(self, PackedVector2Array(well.route.runout), 2020, 2150, Patch.POWDER, true)
	snow.cover($SummitWorkshop, $SummitWorkshop.snow, 645, 1510, Patch.SLUSH)
	snow.cover($SummitWorkshop, Fields.profile($SummitWorkshop/UpperGallery), 900, 1430, Patch.TRACK, true)
	_lay_furnace_snow(snow)

func _bank_edge(col: CollisionShape2D) -> PackedVector2Array:
	var hull := Geometry2D.convex_hull((col.shape as ConvexPolygonShape2D).points)
	var top := PackedVector2Array()
	for i in range(1, hull.size()):
		if hull[i].x > hull[i - 1].x:
			if top.is_empty():
				top.append(to_local(col.to_global(hull[i - 1])))
			top.append(to_local(col.to_global(hull[i])))
	return top

func _lay_furnace_snow(snow: Fields) -> void:
	# The sand tram and flue are dry alternatives to the two furnace sumps.
	var canal := $CastingCanal
	snow.cover(canal, canal.ground, 1780, 3410, Patch.SLUSH)
	snow.cover(canal, canal.ground, 4510, 6280, Patch.SLUSH)
	snow.haul($CastingCanal/Flue)
	snow.haul($CastingCanal/Tram)
	# The bell platform is a stopping place between two runs of tramway.
	snow.haul($CastingCanal/ColdFlue, 6010, 6840)
	snow.haul($CastingCanal/Flow)
	snow.haul($CastingCanal/Drum, 1220)
	# The roof haul starts beyond the crown sling and ends before the ingot door.
	snow.haul($CastingCanal/Refinery, 1380, 1880)
	for rail in [$CastingCanal/Cinders, $CastingCanal/Grate, $CastingCanal/Mould]:
		snow.haul(rail)
	snow.haul($CastingCanal/Pour, 6200, 6740)
	var furnace := $Counterpoise
	snow.cover(furnace, furnace.ground, 1700, 3540, Patch.SLUSH)
	snow.cover(furnace, furnace.ground, 5550, 8660, Patch.TRACK)
	# Follow both metal return lines, stopping short of the lift berths.
	snow.haul($Counterpoise/Pewter, 620)
	snow.haul($Counterpoise/Silver)
	snow.haul($Counterpoise/Black, 3140, 3850)
	snow.haul($Counterpoise/Copper, 8610, 9600)
	snow.haul($Counterpoise/Tongs)

func _connect_mine_shelter() -> void:
	const Deck := preload("res://scripts/systems/SnowCrossing.gd")
	# Keep the melt slot over the river open. A short hop lands on the rising
	# rail, while dropping through the slot still leads to the inspection walk.
	var roof := PackedVector2Array()
	for line in [
		PackedVector2Array([Vector2(1844,776),Vector2(1900,759),Vector2(2042,684),Vector2(2100,670)]),
		PackedVector2Array([Vector2(2200,670),Vector2(2248,678),Vector2(2370,755),Vector2(2434,780)]),
		PackedVector2Array([Vector2(2448,780),Vector2(2500,763),Vector2(2626,666),Vector2(2680,650)])
	]:
		var deck := Deck.new()
		deck.name = "MineSpan%d" % int(line[0].x)
		deck.position = line[0]
		deck.z_index = -2
		deck.profile = Transform2D(0,-deck.position) * line
		deck.rope_rail = roof.is_empty()
		add_child(deck)
		roof.append_array(line)
	# Brace the span on the actual river banks, not the breakable ice below.
	Span.span(self, Span.TRESTLE, roof.slice(0,5), PackedVector2Array([
		Vector2(1850,1000),Vector2(1920,971),Vector2(1980,962),Vector2(2020,962)]), -4)
	Span.span(self, Span.FOUNDRY, roof.slice(4,8), Span.slab_edge(self,"FloorMidC"), -4, true)
	Span.span(self, Span.TRESTLE, roof.slice(8), Span.slab_edge(self,"FloorMidC"), -4)
	Span.below_floor(self,"MidPlatC",780)

# The ramp overlaps the shelf, but their undersides meet 40 px apart.
# One tapered fringe hides this step without adding another walkable edge.
func _hang_ice(slab: CollisionShape2D, ramp: CollisionShape2D, depth: float, flip := false) -> void:
	var left := to_local(slab.to_global(slab.shape.get_rect().end))
	var right := to_local(ramp.to_global(ramp.shape.get_rect().end))
	var edge := PackedVector2Array([left - Vector2(slab.shape.get_rect().size.x, 0),
		left - Vector2(76, 0), left.lerp(right, 0.6) - Vector2(19, 9), right])
	var top := Transform2D(0, Vector2.UP * (depth * 0.31 + 6.0))
	var bottom := Transform2D(0, Vector2.DOWN * depth * 0.69)
	Span.span(self, Span.FRINGE, top * edge, bottom * edge, -1, flip)

func _setup_noncombat_interaction() -> void:
	var lantern := ensure_world_interaction({
		"name": "RelightBlueEntranceLantern",
		"id": "ice_cave_blue_lantern_relit",
		"position": Vector2(750, 738),
		"display_name": "蓝灯洞口主灯",
		"prompt": "点灯",
		"completion": "蓝灯亮了，冰塔偏了头。",
		"style": 3,
	})
	# The one-way lip overlaps the lamp's approach, not a wall between the two.
	lantern.countertop = $SlopeDeepEntry

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	var surveying := is_instance_valid(_player) and _player.is_on_floor() and absf(_player.velocity.x) < 65.0 and Input.is_action_pressed("brake")
	var lit := GameManager.has_story_flag("ice_cave_blue_lantern_relit")
	_lamp_focus = move_toward(_lamp_focus, 1.0 if surveying and lit else 0.0, delta * 2.5)
	# The broken lake gauge holds a bearing long enough to board the car.
	# Only the light persists; leaving the brake always restores enemy tracking.
	if not lit or not GameManager.has_story_flag("highland_wind_trace"):
		_lamp_memory = 0.0
	else:
		_lamp_memory = maxf(_lamp_focus, _lamp_memory - delta * 0.65)

func _process(delta: float) -> void:
	super._process(delta)
	_update_cave_darkness_overlay(delta)

func blocks_turret_sight(_at: Vector2) -> bool:
	# A deliberate brake can break a tracking beam, but not a committed shot.
	return _lamp_focus >= 0.75

func get_rest_pacing_plan() -> Array[Dictionary]:
	return [
		{"from": "SavePoint1", "to": "SavePoint2", "target_seconds": 105.0},
		{"from": "SavePoint1", "to": "SavePoint3", "target_seconds": 115.0},
		{"from": "SavePoint2", "to": "SavePoint4", "target_seconds": 100.0},
		{"from": "SavePoint3", "to": "SavePoint4", "target_seconds": 95.0},
		{"from": "SavePoint3", "to": "CastRest", "target_seconds": 155.0},
	]

func _upgrade_map_readability() -> void:
	_MAP_VISUAL_HELPER.ensure_canvas_backdrop(
		self,
		VISIBILITY_DARK_COLOR,
		Color(0.20, 0.38, 0.56, 0.20)
	)
	_add_cave_macro_world()
	_MAP_VISUAL_HELPER.add_missing_collision_visuals(self, {
		"FloorDeep": Color(0.14, 0.30, 0.50, 0.97),
		"Deep": Color(0.12, 0.26, 0.44, 0.96),
		"Upper": Color(0.44, 0.70, 0.92, 0.96),
		"Mid": Color(0.32, 0.54, 0.78, 0.97),
		"Bridge": Color(0.42, 0.66, 0.88, 0.96),
		"Plat": Color(0.38, 0.62, 0.84, 0.95),
		"Slope": Color(0.36, 0.58, 0.82, 0.97),
		"Wall": Color(0.08, 0.15, 0.26, 0.98),
	})
	_MAP_VISUAL_HELPER.apply_snow_covered_collision_terrain(
		self,
		_CAVE_DARK_SURFACE,
		Vector2(0.74, 0.74),
		0.045,
		Color(0.60, 0.82, 1.0, 0.96),
		0.30,
		22.0
	)
	_add_cave_route_landmarks()
	_dress_mine_banks()

func _dress_mine_banks() -> void:
	const ROCK := preload("res://assets/generated/foregrounds/slate_icewall.webp")
	const RIME := preload("res://assets/generated/foregrounds/mine_beacons.webp")
	const FACE := Rect2(542, 33, 976, 968)
	const CRYSTALS := Rect2(621, 749, 632, 337)
	# Keep the lower opening clear. The fringe follows the underside of the
	# upper fork, never its walkable edge or the mouth of the shaft.
	var ramp: Node2D = $SlopeDeepEntry
	var underside: PackedVector2Array = ramp.valley_floor.slice(0, 6)
	var top := Transform2D(0, Vector2.UP * 14.0)
	var bottom := Transform2D(0, Vector2.DOWN * 15.0)
	Span.span(ramp, Span.FRINGE, top * underside, bottom * underside, -1)
	var banks := Node2D.new()
	banks.name = "MineBanks"
	banks.z_index = -5
	banks.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(banks)
	banks.draw.connect(func() -> void:
		banks.draw_texture_rect_region(ROCK, Rect2(866, 478, 310, 645), FACE, Color("#5382aeaa"))
		banks.draw_texture_rect_region(ROCK, Rect2(2687, 611, 198, 179), FACE, Color("#6a8ba7"))
		banks.draw_texture_rect_region(ROCK, Rect2(4510, 251, 423, 905), FACE, Color("#7093b0"))
		banks.draw_texture_rect_region(RIME, Rect2(351, 729, 113, 59), CRYSTALS, Color("#88b3d7"))
		banks.draw_texture_rect_region(RIME, Rect2(2480, 433, 115, 60), CRYSTALS, Color("#6e9dc8"))
		banks.draw_texture_rect_region(RIME, Rect2(3081, 452, 78, 41), CRYSTALS, Color("#a5cfe6"))
	)

func _add_cave_macro_world() -> void:
	if has_node("GeneratedCaveWorld"):
		return
	var world := Node2D.new()
	world.name = "GeneratedCaveWorld"
	world.z_index = -18
	add_child(world)
	_MAP_VISUAL_HELPER.add_region_foreground_set(
		world,
		"CaveLanternForegroundSet",
		_CAVE_FOREGROUND_TEXTURE,
		[
			{"position": Vector2(480, 560), "scale": 0.40, "z_index": -2},
			{"position": Vector2(1760, 500), "scale": 0.34, "flip_h": true, "z_index": -2},
			{"position": Vector2(3200, 580), "scale": 0.38, "z_index": -2},
			{"position": Vector2(4300, 530), "scale": 0.34, "flip_h": true, "z_index": -2},
		],
		3,
		Rect2(0, 100, _MAP_WIDTH, 1040),
		Color(0.44, 0.78, 1.0, 0.42)
	)

	# MountainVista already paints the ceiling and its hanging ice.
	for spire in [
		["DeepIceFangA", Vector2(820, 1090), 70.0, 210.0],
		["DeepIceFangB", Vector2(1760, 1090), 54.0, 170.0],
		["CoreIceFang", Vector2(3480, 790), 82.0, 250.0],
	]:
		_MAP_VISUAL_HELPER.add_ice_spire(
			world,
			String(spire[0]),
			spire[1],
			float(spire[2]),
			float(spire[3]),
			Color(0.50, 0.82, 1.0, 0.30),
			-8
		)

	_MAP_VISUAL_HELPER.add_snow_drift(world, "MidCaveMistA", Vector2(760, 800), 1040.0, 88.0, Color(0.66, 0.86, 1.0, 0.16), -6)
	_MAP_VISUAL_HELPER.add_snow_drift(world, "MidCaveMistB", Vector2(2600, 800), 1180.0, 92.0, Color(0.66, 0.86, 1.0, 0.15), -6)
	_MAP_VISUAL_HELPER.add_snow_drift(world, "DeepColdFog", Vector2(2260, 1100), 1760.0, 110.0, Color(0.50, 0.76, 1.0, 0.14), -6)
	_MAP_VISUAL_HELPER.add_wind_streaks(world, "FallingIceDust", _MAP_WIDTH, 250.0, 1180.0, 58, Vector2(22.0, 70.0), Color(0.78, 0.94, 1.0, 0.11), -5)

func _add_cave_route_landmarks() -> void:
	if has_node("GeneratedCaveRouteLandmarks"):
		return
	var landmarks := Node2D.new()
	landmarks.name = "GeneratedCaveRouteLandmarks"
	landmarks.z_index = -2
	add_child(landmarks)

	_MAP_VISUAL_HELPER.add_route_arch(
		landmarks, "DeepSeamArch", Vector2(2840, 1100), 240.0, 190.0,
		Color(0.28, 0.46, 0.66, 0.58), -1
	)

	for cluster in [
		["MidBlueCrystals", Vector2(1480, 790), 0.64],
		["UpperColdCrystals", Vector2(1980, 492), 0.72],
		["DeepBlueCrystals", Vector2(2460, 1027), 0.88],
	]:
		_MAP_VISUAL_HELPER.add_crystal_cluster(
			landmarks,
			String(cluster[0]),
			cluster[1],
			float(cluster[2]),
			Color(0.54, 0.88, 1.0, 0.40),
			-1
		)


func _ensure_cave_darkness_overlay() -> void:
	if _darkness_layer != null:
		return
	# Read this frame's smoothed scroll, not the previous camera transform.
	var camera: Camera2D = _player.get_node("Camera2D")
	camera.process_priority = process_priority - 1
	_darkness_layer = Veil.new()
	_darkness_layer.name = "CaveDarknessOverlay"
	add_child(_darkness_layer)
	_darkness_material = _darkness_layer.shade
	_glint.find_stations(self)
	_update_cave_darkness_overlay()

# Several trails can share a room. Only the strongest nearby tell on
# the skier's side of the snow can cut a path through the darkness.
func _active_resonance() -> Vector4:
	const RANGE := 485.0
	var best := 0.0
	var light := Vector4.ZERO
	var eye := _player.global_position
	for source in get_tree().get_nodes_in_group(&"enemy"):
		if not source is Node2D: continue
		var distance_sq := eye.distance_squared_to(source.global_position)
		if distance_sq >= RANGE * RANGE: continue
		if not source.has_method(&"light_strength") or not is_ancestor_of(source): continue
		if not source.is_physics_processing() or not source.is_visible_in_tree(): continue
		if _LANES.get_spawn_room_id(source) != GameManager.current_room_id: continue
		var d := sqrt(distance_sq)
		var power: float = source.light_strength() * (1.0 - smoothstep(356.0, RANGE, d))
		var score := power * (1.0 - 0.25 * d / RANGE)
		if score <= best or not _LANES.share_lane(source, _player): continue
		var view := get_canvas_transform()
		var center: Vector2 = view * source.light_origin()
		light = Vector4(center.x,center.y,139.0*view.x.length(),power)
		best = score
	return light

func _relay_light() -> Vector4:
	var focus := maxf(_lamp_focus, _lamp_memory)
	if focus <= 0.0 or _dark_ambush_active:
		return Vector4.ZERO
	var eye := _player.global_position
	for car in _relay_cars:
		if not car.is_active():
			continue
		# Follow the moving glass, but only from a bank of this shaft.
		var rail: PackedVector2Array = car.survey_track()
		var near := Geometry2D.get_closest_point_to_segment(eye, rail[0], rail[1])
		var bank := 1.0 - smoothstep(105.0, 240.0, eye.distance_to(near))
		if bank <= 0.0:
			continue
		var glass := car.get_node("Hanger/BoardingLamp/ReflectedLight") as PointLight2D
		var view := get_canvas_transform()
		var center := view * glass.global_position
		return Vector4(center.x, center.y, 95.0 * view.x.length(), bank * focus * 0.86)
	return Vector4.ZERO

func _update_cave_darkness_overlay(delta := 0.0) -> void:
	if _darkness_material == null or not is_instance_valid(_player):
		return
	# The duel takes the full court. The old waiting hall only needs a lamp.
	var in_court := GameManager.current_room_id in ["chain_crucible","rescue_prism_works","rescue_cast_choir"]
	var strike := _active_resonance()
	if not in_court and strike.w <= 0.0:
		strike = _relay_light()
	_darkness_material.set_shader_parameter("chime", strike)
	# The square maze and the duel keep their original silhouettes.
	var square := GameManager.current_room_id == "black_square_maze"
	_darkness_material.set_shader_parameter("rounding", 0.0 if square or in_court else 0.76)
	var busy := in_court or _dark_ambush_active or strike.w > 0.0
	_darkness_material.set_shader_parameter("reflected", Vector4.ZERO if busy else _glint.reflection(_player))
	var light := 0.0 if _sluices.is_empty() else smoothstep(0.43, 0.94, _sluices[0].lowered)
	if light > 0.0:
		var west := _sluices[0].light()
		var east := _sluices[1].light()
		_darkness_material.set_shader_parameter("gates", Vector4(west.x, west.y, east.x, east.y))
	_darkness_material.set_shader_parameter("lamplight", 0.86 * light)
	var profile := _get_darkness_profile()
	var half_size := Vector2(profile.x, profile.y)
	if in_court: half_size = get_viewport_rect().size * Vector2(0.46,0.40)
	if GameManager.current_room_id in ["chain_memory_room","stamp_walk","echo_vault"]:
		# Show the side fins before the lamp commits to its vertical strike.
		half_size = half_size.max(Vector2(245,228)*_player.get_node("Camera2D").zoom)
	if GameManager.current_room_id != "chain_crucible":
		half_size += Vector2(86, 48) * _lamp_focus
		if EquipmentManager.has_equipment(EquipmentManager.Slot.GOGGLES, 2):
			half_size += Vector2(38, 20)
	# A lift moves the visible passenger, not the collider, until the shaft is dark.
	var light_anchor: Node2D = _player.sprite if _player.is_traversing_depth() else _player
	_darkness_layer.follow(light_anchor, delta, half_size, profile.z, in_court)

# Half width, half height and falloff, all in canvas pixels.
func _get_darkness_profile() -> Vector3:
	if GameManager.current_room_id.begins_with("rescue_cast_"):
		return Vector3(376, 205, 206)
	if _dark_ambush_active and GameManager.current_room_id == "black_square_maze":
		return Vector3(125, 84, 125)
	match GameManager.current_room_id:
		"rescue_prism_pass":
			# Reveal both grades of the mill race without exposing distant rooms.
			return Vector3(367, 219, 168)
		"rescue_prism_0", "rescue_prism_1", "rescue_prism_2":
			return Vector3(300, 209, 172)
		"spillway_turn", "drumhouse": return Vector3(315, 185, 180)
		"bell_hollow", "echo_vault": return Vector3(294, 196, 178)
		"inspection_walk", "buried_river": return Vector3(295, 193, 165)
		"rescue_echo_hall": return Vector3(232, 148, 145)
		"rescue_echo_loft", "rescue_echo_back_ledge": return Vector3(310, 184, 168)
		"blue_lantern_entrance":
			return Vector3(254, 158, 146)
		"black_square_maze":
			return Vector3(150, 100, 150)
		"broken_bridge_well":
			return Vector3(190, 125, 165)
		"white_night_core_antechamber":
			return Vector3(250, 155, 175)
		"giant_lock_room":
			return Vector3(277, 182, 160)
		"chain_crucible":
			return Vector3(560, 300, 105)
		"chain_memory_room":
			return Vector3(240, 145, 155)
	return Vector3(160, 105, 155)

func _setup_cave_rooms() -> void:
	var definitions: Array[Dictionary] = [
		{
			"id": "blue_lantern_entrance",
			"name": "蓝灯洞口",
			"landmark": "入口蓝晶、旧测绘石与第一盏引路灯",
			"challenge_flag": "",
			"rect": Rect2(0, -180, 900, 1630),
			"camera": Rect2(0, -180, 1450, 1260),
			"exits": [
				make_room_exit("entrance_to_highlands", Vector2(40, 705), "left", "blizzard_highlands", "portal"),
				make_room_exit("entrance_to_maze", Vector2(900, 760), "right", "black_square_maze", "main"),
				make_room_exit("entrance_to_spillway", Vector2(780, 1090), "down", "spillway_turn", "branch"),
			],
		},
		{
			"id": "black_square_maze",
			"name": "墨冰迷廊",
			"landmark": "方格灯影、双层冰刻与折返冰室",
			"challenge_flag": _DARK_AMBUSH_FLAG,
			"rect": Rect2(900, -180, 1300, 1630),
			"camera": Rect2(430, -180, 2310, 1460),
			"exits": [
				make_room_exit("maze_to_entrance", Vector2(900, 760), "left", "blue_lantern_entrance", "main"),
				make_room_exit("maze_upper_to_well", Vector2(2200, 520), "right", "broken_bridge_well", "branch"),
				make_room_exit("maze_lower_to_well", Vector2(2200, 1060), "right", "broken_bridge_well", "branch"),
				make_room_exit("maze_to_shaft", Vector2(2136,1090), "down", "inspection_walk", "branch"),
			],
		},
		{
			"id": "broken_bridge_well",
			"name": "碎桥深井",
			"landmark": "三段碎冰桥、深井锁链与高低冰道",
			"challenge_flag": "",
			"rect": Rect2(2200, -180, 1100, 1630),
			"camera": Rect2(1680, -180, 2150, 1460),
			"exits": [
				make_room_exit("well_upper_to_maze", Vector2(2200, 520), "left", "black_square_maze", "branch"),
				make_room_exit("well_lower_to_maze", Vector2(2200, 1060), "left", "black_square_maze", "branch"),
				make_room_exit("well_to_core", Vector2(3300, 680), "right", "white_night_core_antechamber", "main"),
				make_room_exit("well_to_memory", Vector2(2350, 488), "right", "chain_memory_room", "ability", "卡宾"),
			],
		},
		{
			"id": "white_night_core_antechamber",
			"name": "白夜井口",
			"landmark": "寒脉幽光、巨型锁链与门前药箱",
			"challenge_flag": _BOSS3_INTRO_SEEN_FLAG,
			"rect": Rect2(3300, -180, 300, 1630),
			"camera": Rect2(2780, -180, 1370, 1260),
			"exits": [
				make_room_exit("core_to_well", Vector2(3300, 680), "left", "broken_bridge_well", "main"),
				make_room_exit("core_to_giant", Vector2(3600, 760), "right", "giant_lock_room", "boss"),
				make_room_exit("core_to_skip", Vector2(3344,785), "down", "drumhouse", "shortcut", "", "ice_cave_drum_coupled"),
			],
		},
		{
			"id": "giant_lock_room",
			"name": "重链锁室",
			"landmark": "第三锁链和石槽里未化的霜",
			"challenge_flag": _BOSS3_DEFEATED_FLAG,
			"rect": Rect2(3600, -180, 1100, 1630),
			"camera": Rect2(3090, 120, 1610, 1040),
			"exits": [
				make_room_exit("giant_to_core", Vector2(3600, 760), "left", "white_night_core_antechamber", "boss"),
				make_room_exit("giant_to_peak", Vector2(4480, 780), "right", "snowy_peak", "portal", "", _BOSS3_DEFEATED_FLAG),
			],
		},
		{
			"id": "chain_memory_room",
			"name": "回链石室",
			"landmark": "回折冰槽、旧锁链图与师父留下的笔迹",
			"challenge_flag": _CHAIN_MEMORY_CACHE_FLAG,
			"rect": Rect2(2360, 150, 800, 360),
			"camera": Rect2(1840, 60, 1850, 900),
			"exits": [
				make_room_exit("memory_to_well", Vector2(2396, 488), "left", "broken_bridge_well", "ability", "卡宾"),
			],
		},
	]
	# The original full-height room rectangles used to include empty space below the deep road.
	for room in definitions:
		var rect: Rect2 = room.rect
		if rect.end.y == 1450 and room.id != "giant_lock_room":
			rect.end.y = 1090
			room.rect = rect
	definitions.append_array([
		{"id":"spillway_turn","name":"西井回水弯","landmark":"折返木槽与磨白的堰唇",
		"rect":Rect2(350,1090,800,835),"camera":Rect2(190,730,1540,1050),
		"exits":[make_room_exit("spillway_to_entrance",Vector2(780,1090),"up","blue_lantern_entrance","branch"),
			make_room_exit("spillway_to_walk",Vector2(1150,1405),"right","inspection_walk","branch"),
			make_room_exit("spillway_to_river",Vector2(1150,1475),"right","buried_river","main")]},
		{"id":"inspection_walk","name":"量冰栈桥","landmark":"贯穿两层的配重井与铆钉尺",
		"challenge_flag":"underice_inspection_box","rect":Rect2(1150,1090,1970,355),"camera":Rect2(780,800,2670,950),
		"exits":[make_room_exit("walk_to_spillway",Vector2(1150,1405),"left","spillway_turn","branch"),
			make_room_exit("walk_to_maze",Vector2(2136,1090),"up","black_square_maze","branch"),
			make_room_exit("walk_to_river",Vector2(2136,1445),"down","buried_river","branch"),
			make_room_exit("walk_to_drum",Vector2(3120,1415),"right","drumhouse","branch")]},
		{"id":"buried_river","name":"伏冰河床","landmark":"冰下绿水、滴泉和高架桥墩",
		"rect":Rect2(1150,1445,1970,480),"camera":Rect2(760,1020,2710,850),
		"exits":[make_room_exit("river_to_spillway",Vector2(1150,1475),"left","spillway_turn","main"),
			make_room_exit("river_to_walk",Vector2(2136,1445),"up","inspection_walk","branch"),
			make_room_exit("river_to_drum",Vector2(3120,1490),"right","drumhouse","main")]},
		{"id":"drumhouse","name":"东井卷扬房","landmark":"铜轮、立井和绷紧的双股钢索",
		"challenge_flag":"ice_cave_drum_coupled","rect":Rect2(3120,1090,405,835),"camera":Rect2(2430,720,1420,1130),
		"exits":[make_room_exit("drum_to_walk",Vector2(3120,1415),"left","inspection_walk","branch"),
			make_room_exit("drum_to_river",Vector2(3120,1490),"left","buried_river","main"),
			make_room_exit("drum_to_foundry",Vector2(3510,1500),"right","chain_intake","branch"),
			make_room_exit("skip_to_core",Vector2(3344,1090),"up","white_night_core_antechamber","shortcut","","ice_cave_drum_coupled")]},
	])
	var rail_camera := Rect2(4100,900,4390,1010)
	var chime: PackedVector2Array = $ChainFoundry/ChimeSkip.survey_track()
	definitions.append_array([
		{"id":"chain_intake","name":"卸链巷","landmark":"开在卷扬房下方的半扇拱门",
			"rect":Rect2(3525,1370,1135,540),"camera":Rect2(3100,1010,2090,900),"exits":[
			make_room_exit("intake_drum",Vector2(3525,1500),"left","drumhouse","main"),make_room_exit("intake_bed",Vector2(4660,1650),"right","die_bed","main")]},
		{"id":"die_bed","name":"冷模沟","landmark":"下沟的鸣晶甲与上方的吊斗",
			"rect":Rect2(4660,1120,1990,790),"camera":rail_camera,"exits":[make_room_exit("bed_intake",Vector2(4660,1650),"left","chain_intake","main"),
			make_room_exit("bed_rail",Vector2(4760,1549),"up","stamp_walk","branch"),
			make_room_exit("bed_hollow",Vector2(6650,1619),"right","bell_hollow","branch"),
			make_room_exit("chime_descent",chime[0],
				"down","bell_hollow","shortcut","","foundry_return_chime")]},
		{"id":"stamp_walk","name":"压印长栈","landmark":"渡过冷模沟的吊斗与掌印模",
			"challenge_flag":"foundry_third_impression","rect":Rect2(4690,1020,1635,553),"camera":rail_camera,
			"outline":PackedVector2Array([Vector2(4690,1020),Vector2(6325,1020),Vector2(6325,1530),
				Vector2(6080,1440),Vector2(5710,1420),Vector2(5490,1443),
				Vector2(5130,1475),Vector2(4920,1560),Vector2(4690,1573)]),"exits":[
			make_room_exit("walk_bed",Vector2(6325,1518),"down","die_bed","branch")]},
		{"id":"bell_hollow","name":"听冰槽","landmark":"悬铃和垂到槽底的旧矿斗",
			"rect":Rect2(6650,1408,1840,502),"camera":rail_camera,"exits":[
			make_room_exit("hollow_bed",Vector2(6650,1619),"left","die_bed","branch"),
			make_room_exit("hollow_vault",Vector2(8276,1684),"up","echo_vault","branch"),
			make_room_exit("chime_ascent",chime[1],"up","die_bed","shortcut","","foundry_return_chime")]},
		{"id":"echo_vault","name":"回声穹桥","landmark":"冰晶拱顶与铸锤",
			"challenge_flag":"foundry_return_chime","rect":Rect2(6650,700,1840,708),"camera":rail_camera,"exits":[
			make_room_exit("vault_hollow",Vector2(8060,1250),"down","bell_hollow","branch"),
			make_room_exit("vault_bed",Vector2(6650,1330),"left","die_bed","branch")]},
	])
	preload("res://scripts/systems/KeeperChamber.gd").install(self,definitions,"IceCave")
	preload("res://scripts/systems/CastingCanal.gd").new().build(self,definitions)
	const Cage := preload("res://scripts/systems/ShiftCage.gd")
	const Profile := preload("res://scripts/systems/RidgeContour.gd")
	var bed := PackedVector2Array($ChainFoundry.BED)
	Cage.install(self, definitions, "die_bed", Vector2(5440, Profile.height_at(bed, 5440)),
		"black_square_maze", Vector2(1290, Profile.height_at(Fields.profile($FloorUpper), 1290)))
	setup_map_rooms(definitions)

func _ensure_dark_ambush_layout() -> void:
	if has_node(_DARK_AMBUSH_LAYOUT_NAME):
		return
	var layout := Node2D.new()
	layout.name = _DARK_AMBUSH_LAYOUT_NAME
	add_child(layout)
	# Anchor the seal between the gallery soffit and the real ski bed.
	for side in 2:
		var gate := Sluice.new()
		gate.name = [_DARK_AMBUSH_LEFT_GATE, _DARK_AMBUSH_RIGHT_GATE][side]
		gate.position = Vector2(1190 if side == 0 else 1710, 780)
		layout.add_child(gate)
		_sluices.append(gate)
	var trigger := Area2D.new()
	trigger.name = _DARK_AMBUSH_TRIGGER
	trigger.position = Vector2(1450, 690)
	trigger.collision_layer = 0
	trigger.set_collision_mask_value(1, false)
	trigger.set_collision_mask_value(2, true)
	var trigger_shape := CollisionShape2D.new()
	trigger_shape.name = "CollisionShape2D"
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(380, 210)
	trigger_shape.shape = rectangle
	trigger.add_child(trigger_shape)
	trigger.body_entered.connect(_on_dark_ambush_trigger_body_entered)
	layout.add_child(trigger)

func _configure_dark_ambush() -> void:
	var completed := GameManager.has_story_flag(_DARK_AMBUSH_FLAG)
	var trigger := _get_dark_ambush_trigger()
	if trigger != null:
		trigger.set_deferred("monitoring", not completed)
		trigger.set_deferred("monitorable", not completed)
	_set_dark_ambush_locked(false)
	if completed:
		_vent_melt_shaft()

func _vent_melt_shaft() -> void:
	if has_node("ReleasedDraft"): return
	var shaft := preload("res://scenes/systems/WindColumn.tscn").instantiate()
	shaft.name = "ReleasedDraft"
	shaft.position = Vector2(1467, 580)
	shaft.column_size = Vector2(55, 384)
	shaft.jump_entry = true
	shaft.lift_speed = -520
	shaft.landing_drift = 148
	add_child(shaft)
	shaft.mark_launch(Vector2(1426, 780))
	$HUD/Minimap.refresh()

func _on_dark_ambush_trigger_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	# Spawning the ambushers also registers their physics shapes.
	# The room title already introduces the encounter. Keep the reward notice only.
	start_dark_ambush.call_deferred(true, false)

func start_dark_ambush(persist_on_complete: bool = true, play_sound: bool = true) -> bool:
	if _dark_ambush_active or GameManager.has_story_flag(_DARK_AMBUSH_FLAG):
		return false
	_dark_ambush_active = true
	_dark_ambush_remaining = 2
	_dark_ambush_persist_on_complete = persist_on_complete
	_set_dark_ambush_locked(true)
	var trigger := _get_dark_ambush_trigger()
	if trigger != null:
		trigger.set_deferred("monitoring", false)
	# Entries from the gallery, the river and the melt shaft have different landing lines.
	var entry := _player.position.x
	var west := 1266.0 if entry > 1376.0 else 1490.0
	var east := 1634.0 if entry < 1524.0 else 1410.0
	for i in 2:
		var miner := _MINER.instantiate()
		miner.name = "DarkMinerLeft" if i == 0 else "DarkMinerRight"
		miner.position = Vector2(west if i == 0 else east,748)
		miner.emerge_time = 0.38 if i == 0 else 0.62
		miner.max_hp = 48
		miner.attack_damage = 21
		miner.first_wait = 0.59 if i == 0 else 1.73
		miner.face = 1 if miner.position.x < entry else -1
		miner.exp_reward = 9
		miner.gold_min = 1
		miner.gold_max = 2
		miner.defeated.connect(_on_dark_ambush_enemy_defeated, CONNECT_ONE_SHOT)
		add_child(miner)
	if play_sound:
		SoundManager.play_ice_crack()
	return true

func _on_dark_ambush_enemy_defeated() -> void:
	if not _dark_ambush_active:
		return
	_dark_ambush_remaining = maxi(_dark_ambush_remaining - 1, 0)
	if _dark_ambush_remaining == 0:
		complete_dark_ambush(_dark_ambush_persist_on_complete)
	else:
		_set_dark_ambush_locked(true)

func complete_dark_ambush(
	persist_progress: bool = true,
	play_sound: bool = true
) -> bool:
	if not _dark_ambush_active and GameManager.has_story_flag(_DARK_AMBUSH_FLAG):
		return false
	_dark_ambush_active = false
	_dark_ambush_remaining = 0
	GameManager.set_story_flag(_DARK_AMBUSH_FLAG, true)
	GameManager.add_gold(25)
	_set_dark_ambush_locked(false)
	_vent_melt_shaft.call_deferred()
	if play_sound:
		SoundManager.play_ice_crack()
	if persist_progress:
		SaveSystem.save()
	return true

func _set_dark_ambush_locked(is_locked: bool) -> void:
	for gate in _sluices:
		gate.set_lamps(_dark_ambush_remaining if is_locked else 0)

func _get_dark_ambush_trigger() -> Area2D:
	return get_node_or_null("%s/%s" % [_DARK_AMBUSH_LAYOUT_NAME, _DARK_AMBUSH_TRIGGER]) as Area2D

func _enter_crucible() -> void:
	_record_boss3_identity()
	if not GameManager.has_story_flag(_BOSS3_INTRO_SEEN_FLAG):
		GameManager.set_story_flag(_BOSS3_INTRO_SEEN_FLAG, true)
		$HUD.show_echo("第三锁搬链者 · 脊背上的横梁", "奥尔玛")
		if is_instance_valid(_boss3) and _boss3.has_method("play_narrative_intro_pose"):
			_boss3.play_narrative_intro_pose()

func _record_boss3_identity() -> void:
	StoryLogManager.record_entry(
		_BOSS3_IDENTITY_ENTRY_ID,
		"链下的奥尔玛",
		"他拿脊背压着两道锁链。每挪一步，头顶的横梁就往下沉一寸。" + "\n\n" + _BOSS3_INTRO_QUOTE,
		"铸锁炉心",
		"守锁者身份"
	)

func _configure_boss3_flow() -> void:
	if GameManager.has_story_flag(_BOSS3_DEFEATED_FLAG):
		if is_instance_valid(_boss3):
			_boss3.queue_free()

		_set_peak_portal_unlocked(true)
		return
	preload("res://scripts/systems/KeeperChamber.gd").watch_entry(self, _enter_crucible)
	_set_peak_portal_unlocked(false)
	if is_instance_valid(_boss3) and _boss3.has_signal("defeated"):
		_boss3.defeated.connect(_on_boss3_defeated, CONNECT_ONE_SHOT)

func _set_peak_portal_unlocked(is_unlocked: bool) -> void:
	if not is_instance_valid(_portal_to_peak):
		return
	_portal_to_peak.set_deferred("monitoring", is_unlocked)
	_portal_to_peak.set_deferred("monitorable", is_unlocked)
	if is_instance_valid(_portal_collision):
		_portal_collision.set_deferred("disabled", not is_unlocked)
	_portal_to_peak.get_node("TrailProp").set_barred(not is_unlocked)

func _on_boss3_defeated() -> void:
	GameManager.set_story_flag(_BOSS3_DEFEATED_FLAG, true)
	_set_peak_portal_unlocked(true)
	var ending := _BOSS3_DEFEAT_QUOTE
	var echo := "他松开了链子。头顶的横梁一动没动。"
	if StoryLogManager.is_read("organ_stop"):
		echo = "铁链落进石槽，横梁一动没动。我抢了半拍，井底那把锤也跟着抢了半拍。"
		ending = echo + "\n槽边一深一浅，是师父的板痕。"
	StoryLogManager.add_postscript(_BOSS3_IDENTITY_ENTRY_ID, ending)
	$HUD.keeper_farewell(echo, "奥尔玛")
	SaveSystem.save()
