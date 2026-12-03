extends "res://scripts/systems/BaseMap.gd"
# 地下冰窟 — 极暗区域，深处有雪崩巨人（掉落卡宾技能）
# 主灯鼓励停板辨路；高级雪镜在移动时也能扩大视野。

const _MAP_VISUAL_HELPER := preload("res://scripts/systems/MapVisualHelper.gd")
const _ICE_CAT_SCENE := preload("res://scenes/enemies/IceCat.tscn")
const _ICE_CAVE_PAINTERLY_BACKDROP := "res://assets/generated/backgrounds/ice_cave_painterly_backdrop.png"
const _CAVE_ENTRY_SURFACE := "res://assets/generated/terrain/cave_entry_frost_surface.png"
const _CAVE_BLUE_WALL_SURFACE := "res://assets/generated/terrain/cave_blue_wall_surface.png"
const _CAVE_DARK_SURFACE := "res://assets/generated/terrain/cave_dark_labyrinth_surface.png"
const _CAVE_CORE_SURFACE := "res://assets/generated/terrain/cave_white_night_core_surface.png"
const _CAVE_FOREGROUND_TEXTURE := "res://assets/generated/foregrounds/ice_cave_lantern_foreground.png"
const _MAP_WIDTH := 4600.0
const VISIBILITY_DARK_COLOR := Color(0.05, 0.08, 0.15, 1.0)  # 背景极暗色调
const _BOSS3_DEFEATED_FLAG := "boss3_defeated"
const _BOSS3_INTRO_SEEN_FLAG := "boss3_intro_seen"
const _BOSS3_INTRO_QUOTE := "锁链铆牌上只剩一个名字：奥尔玛，第三锁搬链者。\n他扯紧锁链、砸向地面，山腹里的白夜也随之呼吸。"
const _BOSS3_DEFEAT_QUOTE := "锁链落进新凿的槽。槽边一深一浅，是师父的板痕。\n原来她已经替守门人分走了重量。还差王冠那一头。"
const _BOSS3_IDENTITY_ENTRY_ID := "boss_identity_third_lock"
const _DARK_AMBUSH_FLAG := "ice_cave_dark_ambush_complete"
const _CHAIN_MEMORY_CACHE_FLAG := "hidden_cache_chain_memory"
const _DARKNESS_LAYER := 4
const _HUD_LAYER_ABOVE_DARKNESS := 8
const _DARKNESS_VIEW_HALF_SIZE := Vector2(160.0, 105.0)
const _DARKNESS_FEATHER := 155.0
const _DARKNESS_OUTER_COLOR := Color(0.006, 0.018, 0.050, 0.96)
const _DARKNESS_RIM_COLOR := Color(0.34, 0.70, 1.0, 0.20)
const _DARKNESS_EDGE_GLOW := 0.18
const _DARKNESS_GRAIN_STRENGTH := 0.035
const _DARKNESS_BREATH_AMOUNT := 9.0
const _DARKNESS_BREATH_SPEED := 1.8
const _BOSS3_ARENA_GATE_NAME := "Boss3ArenaGate"
const _BOSS3_ARENA_TRIGGER_NAME := "Boss3ArenaEntranceTrigger"
const _BOSS3_ARENA_LAYOUT_NAME := "GeneratedBoss3ArenaLayout"
const _DARK_AMBUSH_LAYOUT_NAME := "GeneratedDarkAmbush"
const _DARK_AMBUSH_LEFT_GATE := "DarkAmbushLeftGate"
const _DARK_AMBUSH_RIGHT_GATE := "DarkAmbushRightGate"
const _DARK_AMBUSH_TRIGGER := "DarkAmbushTrigger"
const _DARKNESS_SHADER_CODE := \
	"shader_type canvas_item;\n" + \
	"uniform vec2 center_uv = vec2(0.5, 0.5);\n" + \
	"uniform vec2 viewport_size = vec2(1280.0, 720.0);\n" + \
	"uniform vec2 half_size = vec2(160.0, 105.0);\n" + \
	"uniform float feather = 155.0;\n" + \
	"uniform float time = 0.0;\n" + \
	"uniform vec4 darkness_color : source_color = vec4(0.006, 0.018, 0.050, 0.96);\n" + \
	"uniform vec4 rim_color : source_color = vec4(0.34, 0.70, 1.0, 0.20);\n" + \
	"uniform float edge_glow = 0.18;\n" + \
	"uniform float grain_strength = 0.035;\n" + \
	"uniform float breath_amount = 9.0;\n" + \
	"uniform float breath_speed = 1.8;\n" + \
	"void fragment() {\n" + \
	"	vec2 pixel = SCREEN_UV * viewport_size;\n" + \
	"	vec2 center = center_uv * viewport_size;\n" + \
	"	float breath = sin(time * breath_speed) * breath_amount;\n" + \
	"	vec2 active_half_size = half_size + vec2(breath, breath * 0.62);\n" + \
	"	vec2 box_delta = abs(pixel - center) - active_half_size;\n" + \
	"	float signed_distance = length(max(box_delta, vec2(0.0))) + min(max(box_delta.x, box_delta.y), 0.0);\n" + \
	"	float darkness = smoothstep(0.0, feather, signed_distance);\n" + \
	"	float edge = 1.0 - smoothstep(0.0, feather * 0.65, abs(signed_distance));\n" + \
	"	float grain = fract(sin(dot(pixel + vec2(time * 17.0, time * 29.0), vec2(12.9898, 78.233))) * 43758.5453);\n" + \
	"	float grain_alpha = (grain - 0.5) * grain_strength * darkness;\n" + \
	"	vec3 veil_color = mix(darkness_color.rgb, rim_color.rgb, edge * edge_glow);\n" + \
	"	COLOR = vec4(veil_color, clamp(darkness_color.a * darkness + grain_alpha, 0.0, darkness_color.a));\n" + \
	"}\n"

@onready var _boss3: Node2D = $AvalancheGiantBoss
@onready var _portal_to_peak: Area2D = $PortalToPeak
@onready var _portal_label: Label = $PortalToPeak/PortalLabel
@onready var _portal_collision: CollisionShape2D = $PortalToPeak/CollisionShape2D

var _darkness_layer: CanvasLayer = null
var _darkness_material: ShaderMaterial = null
var _darkness_time := 0.0
var _lamp_focus := 0.0
var _dark_ambush_active := false
var _dark_ambush_remaining := 0
var _dark_ambush_persist_on_complete := true

func _ready() -> void:
	_ensure_chain_memory_room_geometry()
	_upgrade_map_readability()
	add_child(preload("res://scenes/maps/UnderIceWorks.tscn").instantiate())
	add_child(preload("res://scenes/maps/ChainFoundry.tscn").instantiate())
	super._ready()
	_setup_cave_rooms()
	_setup_noncombat_interaction()
	preload("res://scripts/systems/AlpineExposure.gd").install(self)
	_ensure_dark_ambush_layout()
	_configure_dark_ambush()
	_configure_boss3_flow()
	_ensure_cave_darkness_overlay()

func _setup_noncombat_interaction() -> void:
	ensure_world_interaction({
		"name": "RelightBlueEntranceLantern",
		"id": "ice_cave_blue_lantern_relit",
		"position": Vector2(750, 698),
		"display_name": "蓝灯洞口主灯",
		"prompt": "重燃蓝灯",
		"completion": "蓝灯有了回声。在地面按住刹车，等雪尘落下，就能看清前面的落脚点。",
		"style": 3,
	})

func _process(delta: float) -> void:
	super._process(delta)
	_darkness_time += delta
	var surveying := is_instance_valid(_player) and _player.is_on_floor() and absf(_player.velocity.x) < 65.0 and Input.is_action_pressed("brake")
	var lit := GameManager.has_story_flag("ice_cave_blue_lantern_relit")
	_lamp_focus = move_toward(_lamp_focus, 1.0 if surveying and lit else 0.0, delta * 2.5)
	_update_cave_darkness_overlay()

func get_rest_pacing_plan() -> Array[Dictionary]:
	return [
		{"from": "SavePoint1", "to": "SavePoint2", "target_seconds": 105.0},
		{"from": "SavePoint1", "to": "SavePoint3", "target_seconds": 115.0},
		{"from": "SavePoint2", "to": "SavePoint4", "target_seconds": 100.0},
		{"from": "SavePoint3", "to": "SavePoint4", "target_seconds": 95.0},
	]

func _upgrade_map_readability() -> void:
	_MAP_VISUAL_HELPER.ensure_canvas_backdrop(
		self,
		VISIBILITY_DARK_COLOR,
		Color(0.20, 0.38, 0.56, 0.20)
	)
	_ensure_boss3_arena_layout()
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
	_add_cave_route_guides()
	_add_cave_rune_wayfinding()

func _add_cave_macro_world() -> void:
	if has_node("GeneratedCaveWorld"):
		return
	var world := Node2D.new()
	world.name = "GeneratedCaveWorld"
	world.z_index = -18
	add_child(world)
	_MAP_VISUAL_HELPER.add_handpainted_panel(
		world, "CaveEntrySurface", _CAVE_ENTRY_SURFACE,
		Vector2(560, 720), Vector2(1100, 860), Color(0.58, 0.74, 0.92, 0.18), -13
	)
	_MAP_VISUAL_HELPER.add_handpainted_panel(
		world, "BlueWallSurface", _CAVE_BLUE_WALL_SURFACE,
		Vector2(1580, 650), Vector2(1150, 900), Color(0.44, 0.76, 0.98, 0.16), -13
	)
	_MAP_VISUAL_HELPER.add_handpainted_panel(
		world, "DarkLabyrinthSurface", _CAVE_DARK_SURFACE,
		Vector2(2750, 730), Vector2(1450, 900), Color(0.34, 0.48, 0.72, 0.22), -13
	)
	_MAP_VISUAL_HELPER.add_handpainted_panel(
		world, "WhiteNightCoreSurface", _CAVE_CORE_SURFACE,
		Vector2(4040, 720), Vector2(1200, 860), Color(0.56, 0.78, 1.0, 0.20), -13
	)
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

	_MAP_VISUAL_HELPER.add_painterly_backdrop(
		world,
		_ICE_CAVE_PAINTERLY_BACKDROP,
		"GeneratedCavePainterlyBackdrop",
		_MAP_WIDTH,
		690.0,
		1040.0,
		Color(0.72, 0.90, 1.0, 0.38),
		-38
	)
	_add_cave_ceiling(world)
	_MAP_VISUAL_HELPER.add_mountain_layer(
		world,
		"BuriedMountainShell",
		_MAP_WIDTH,
		1500.0,
		PackedVector2Array([
			Vector2(-360, 1120),
			Vector2(160, 980),
			Vector2(520, 1080),
			Vector2(920, 780),
			Vector2(1280, 960),
			Vector2(1680, 690),
			Vector2(2120, 980),
			Vector2(2540, 740),
			Vector2(2980, 1040),
			Vector2(3380, 760),
			Vector2(3860, 940),
			Vector2(4560, 820),
		]),
		Color(0.035, 0.075, 0.14, 0.90),
		-18,
		Color(0.42, 0.62, 0.82, 0.20)
	)
	_MAP_VISUAL_HELPER.add_mountain_layer(
		world,
		"InnerIceTerraces",
		_MAP_WIDTH,
		1390.0,
		PackedVector2Array([
			Vector2(-260, 940),
			Vector2(260, 820),
			Vector2(640, 900),
			Vector2(1040, 640),
			Vector2(1420, 760),
			Vector2(1860, 570),
			Vector2(2260, 840),
			Vector2(2700, 620),
			Vector2(3140, 900),
			Vector2(3620, 650),
			Vector2(4460, 780),
		]),
		Color(0.10, 0.20, 0.34, 0.84),
		-15,
		Color(0.70, 0.90, 1.0, 0.28)
	)

	_add_cave_ice_ribs(world)

	for spire in [
		["CeilingFangA", Vector2(410, 238), 72.0, -230.0],
		["CeilingFangB", Vector2(880, 238), 58.0, -180.0],
		["CeilingFangC", Vector2(1480, 214), 96.0, -310.0],
		["CeilingFangD", Vector2(2300, 226), 78.0, -240.0],
		["CeilingFangE", Vector2(3100, 210), 92.0, -290.0],
		["CeilingFangF", Vector2(3820, 238), 66.0, -210.0],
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

func _add_cave_ceiling(world: Node2D) -> void:
	if world.has_node("CaveCeilingMass"):
		return
	var lower_edge := PackedVector2Array([
		Vector2(-420, 250),
		Vector2(160, 180),
		Vector2(460, 260),
		Vector2(760, 160),
		Vector2(1180, 235),
		Vector2(1520, 130),
		Vector2(1960, 245),
		Vector2(2380, 150),
		Vector2(2820, 250),
		Vector2(3180, 145),
		Vector2(3660, 230),
		Vector2(4200, 170),
		Vector2(4620, 245),
	])
	var ceiling_points := PackedVector2Array([
		Vector2(-420, -220),
		Vector2(_MAP_WIDTH + 420.0, -220),
		Vector2(_MAP_WIDTH + 420.0, 245),
	])
	for index in range(lower_edge.size() - 1, -1, -1):
		ceiling_points.append(lower_edge[index])
	ceiling_points.append(Vector2(-420, 245))

	var ceiling := Polygon2D.new()
	ceiling.name = "CaveCeilingMass"
	ceiling.polygon = ceiling_points
	ceiling.color = Color(0.025, 0.052, 0.10, 0.96)
	ceiling.z_index = -17
	world.add_child(ceiling)

	var rim := Line2D.new()
	rim.name = "CaveCeilingRim"
	rim.points = lower_edge
	rim.width = 3.0
	rim.default_color = Color(0.44, 0.70, 0.90, 0.16)
	rim.z_index = -16
	rim.joint_mode = Line2D.LINE_JOINT_ROUND
	rim.begin_cap_mode = Line2D.LINE_CAP_ROUND
	rim.end_cap_mode = Line2D.LINE_CAP_ROUND
	world.add_child(rim)

func _add_cave_ice_ribs(world: Node2D) -> void:
	if world.has_node("CaveIceRibs"):
		return
	var ribs := Node2D.new()
	ribs.name = "CaveIceRibs"
	ribs.z_index = -12
	world.add_child(ribs)
	var rib_paths := [
		PackedVector2Array([Vector2(280, 220), Vector2(690, 790), Vector2(1020, 1100)]),
		PackedVector2Array([Vector2(1160, 150), Vector2(1380, 520), Vector2(1740, 1080)]),
		PackedVector2Array([Vector2(2040, 230), Vector2(2340, 720), Vector2(2680, 1100)]),
		PackedVector2Array([Vector2(3000, 170), Vector2(3260, 620), Vector2(3680, 1060)]),
	]
	for index in range(rib_paths.size()):
		var rib := Line2D.new()
		rib.name = "IceRib%d" % index
		rib.points = rib_paths[index]
		rib.width = 3.0
		rib.default_color = Color(0.42, 0.68, 0.90, 0.10)
		rib.joint_mode = Line2D.LINE_JOINT_ROUND
		rib.begin_cap_mode = Line2D.LINE_CAP_ROUND
		rib.end_cap_mode = Line2D.LINE_CAP_ROUND
		ribs.add_child(rib)

func _add_cave_route_landmarks() -> void:
	if has_node("GeneratedCaveRouteLandmarks"):
		return
	var landmarks := Node2D.new()
	landmarks.name = "GeneratedCaveRouteLandmarks"
	landmarks.z_index = -2
	add_child(landmarks)

	for arch in [
		["EntryMouthArch", Vector2(500, 800), 190.0, 150.0],
		["UpperGalleryArch", Vector2(1760, 500), 210.0, 170.0],
		["DeepSeamArch", Vector2(2840, 1100), 240.0, 190.0],
		["CoreSealArch", Vector2(3860, 800), 220.0, 190.0],
	]:
		_MAP_VISUAL_HELPER.add_route_arch(
			landmarks,
			String(arch[0]),
			arch[1],
			float(arch[2]),
			float(arch[3]),
			Color(0.28, 0.46, 0.66, 0.58),
			-1
		)

	for cluster in [
		["EntryBlueCrystals", Vector2(620, 792), 0.70],
		["MidBlueCrystals", Vector2(1480, 790), 0.64],
		["UpperColdCrystals", Vector2(1980, 492), 0.72],
		["DeepBlueCrystals", Vector2(2460, 1092), 0.88],
		["BossSealCrystals", Vector2(3700, 790), 0.80],
	]:
		_MAP_VISUAL_HELPER.add_crystal_cluster(
			landmarks,
			String(cluster[0]),
			cluster[1],
			float(cluster[2]),
			Color(0.54, 0.88, 1.0, 0.40),
			-1
		)

	for cairn in [
		["EntryCairn", Vector2(250, 760)],
		["MidCairn", Vector2(2150, 640)],
		["DeepCairn", Vector2(1760, 1060)],
		["CoreCairn", Vector2(3300, 640)],
		["BossCairn", Vector2(4050, 780)],
		["PeakExitCairn", Vector2(4480, 780)],
	]:
		_MAP_VISUAL_HELPER.add_small_cairn(
			landmarks,
			String(cairn[0]),
			cairn[1],
			Color(0.52, 0.66, 0.82, 0.88),
			1
		)

func _add_cave_route_guides() -> void:
	if has_node("RouteGuides"):
		return
	var guides := Node2D.new()
	guides.name = "RouteGuides"
	guides.z_index = -2
	add_child(guides)

	_MAP_VISUAL_HELPER.add_route_line(
		guides,
		"MiddleCaveRoute",
		PackedVector2Array([
			Vector2(180, 762),
			Vector2(540, 762),
			Vector2(920, 782),
			Vector2(1450, 762),
			Vector2(2150, 650),
			Vector2(2550, 762),
			Vector2(3300, 660),
			Vector2(3520, 760),
			Vector2(4050, 780),
			Vector2(4480, 780),
		]),
		Color(0.80, 0.96, 1.0, 0.38),
		2.6
	)
	_MAP_VISUAL_HELPER.add_route_line(
		guides,
		"UpperGoggleRoute",
		PackedVector2Array([
			Vector2(650, 680),
			Vector2(1000, 640),
			Vector2(1250, 560),
			Vector2(1600, 466),
			Vector2(1880, 466),
			Vector2(2300, 560),
			Vector2(2750, 660),
			Vector2(3300, 660),
		]),
		Color(0.54, 0.86, 1.0, 0.34),
		2.1
	)
	_MAP_VISUAL_HELPER.add_route_line(
		guides,
		"DeepCarvingRoute",
		PackedVector2Array([
			Vector2(900, 802),
			Vector2(1050, 940),
			Vector2(1400, 1060),
			Vector2(1760, 1060),
			Vector2(2100, 1040),
			Vector2(2520, 1040),
			Vector2(3000, 1080),
			Vector2(3520, 760),
			Vector2(4050, 780),
		]),
		Color(0.66, 0.90, 1.0, 0.32),
		2.4
	)
	for marker in [
		["EntryBreather", Vector2(250, 742)],
		["UpperReward", Vector2(1880, 448)],
		["DeepWarning", Vector2(1760, 1040)],
		["CoreWarning", Vector2(3300, 622)],
		["BossGate", Vector2(3600, 742)],
		["PeakExit", Vector2(4480, 762)],
	]:
		_MAP_VISUAL_HELPER.add_waypoint_diamond(
			guides,
			String(marker[0]),
			marker[1],
			Color(0.86, 0.98, 1.0, 0.68),
			8.0
		)

func _ensure_cave_darkness_overlay() -> void:
	if _darkness_layer != null:
		return
	var hud := get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.layer = max(hud.layer, _HUD_LAYER_ABOVE_DARKNESS)

	_darkness_layer = CanvasLayer.new()
	_darkness_layer.name = "CaveDarknessOverlay"
	_darkness_layer.layer = _DARKNESS_LAYER
	add_child(_darkness_layer)

	var shader := Shader.new()
	shader.code = _DARKNESS_SHADER_CODE
	_darkness_material = ShaderMaterial.new()
	_darkness_material.shader = shader
	_darkness_material.set_shader_parameter("half_size", _DARKNESS_VIEW_HALF_SIZE)
	_darkness_material.set_shader_parameter("feather", _DARKNESS_FEATHER)
	_darkness_material.set_shader_parameter("darkness_color", _DARKNESS_OUTER_COLOR)
	_darkness_material.set_shader_parameter("rim_color", _DARKNESS_RIM_COLOR)
	_darkness_material.set_shader_parameter("edge_glow", _DARKNESS_EDGE_GLOW)
	_darkness_material.set_shader_parameter("grain_strength", _DARKNESS_GRAIN_STRENGTH)
	_darkness_material.set_shader_parameter("breath_amount", _DARKNESS_BREATH_AMOUNT)
	_darkness_material.set_shader_parameter("breath_speed", _DARKNESS_BREATH_SPEED)

	var veil := ColorRect.new()
	veil.name = "Veil"
	veil.anchor_right = 1.0
	veil.anchor_bottom = 1.0
	veil.offset_left = 0.0
	veil.offset_top = 0.0
	veil.offset_right = 0.0
	veil.offset_bottom = 0.0
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.material = _darkness_material
	_darkness_layer.add_child(veil)
	_update_cave_darkness_overlay()

func _update_cave_darkness_overlay() -> void:
	if _darkness_material == null or not is_instance_valid(_player):
		return
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var screen_position: Vector2 = _player.get_global_transform_with_canvas().origin
	var center_uv := Vector2(
		clampf(screen_position.x / viewport_size.x, 0.0, 1.0),
		clampf(screen_position.y / viewport_size.y, 0.0, 1.0)
	)
	_darkness_material.set_shader_parameter("time", _darkness_time)
	_darkness_material.set_shader_parameter("center_uv", center_uv)
	_darkness_material.set_shader_parameter("viewport_size", viewport_size)
	var profile := _get_darkness_profile()
	var half_size: Vector2 = profile["half_size"]
	if GameManager.current_room_id != "giant_lock_room":
		half_size += Vector2(86, 48) * _lamp_focus
		if EquipmentManager.has_equipment(EquipmentManager.Slot.GOGGLES, 2):
			half_size += Vector2(38, 20)
	_darkness_material.set_shader_parameter("half_size", half_size)
	_darkness_material.set_shader_parameter("feather", profile["feather"])
	var darkness_alpha: float = profile["alpha"]
	_darkness_material.set_shader_parameter(
		"darkness_color",
		Color(_DARKNESS_OUTER_COLOR.r, _DARKNESS_OUTER_COLOR.g, _DARKNESS_OUTER_COLOR.b, darkness_alpha)
	)

func _get_darkness_profile() -> Dictionary:
	if _dark_ambush_active:
		return {"half_size": Vector2(125, 84), "feather": 125.0, "alpha": 0.985}
	match GameManager.current_room_id:
		"rescue_prism_0", "rescue_prism_1", "rescue_prism_2":
			return {"half_size":Vector2(300,209),"feather":172.0,"alpha":0.88}
		"spillway_turn", "drumhouse": return {"half_size":Vector2(315,185),"feather":180.0,"alpha":0.88}
		"inspection_walk", "buried_river": return {"half_size":Vector2(295,193),"feather":165.0,"alpha":0.90}
		"rescue_echo_hall": return {"half_size":Vector2(232,148),"feather":145.0,"alpha":0.91}
		"rescue_echo_loft": return {"half_size":Vector2(310,184),"feather":168.0,"alpha":0.83}
		"blue_lantern_entrance":
			return {"half_size": Vector2(270, 170), "feather": 170.0, "alpha": 0.88}
		"black_square_maze":
			return {"half_size": Vector2(150, 100), "feather": 150.0, "alpha": 0.97}
		"broken_bridge_well":
			return {"half_size": Vector2(190, 125), "feather": 165.0, "alpha": 0.95}
		"white_night_core_antechamber":
			return {"half_size": Vector2(250, 155), "feather": 175.0, "alpha": 0.90}
		"giant_lock_room":
			return {"half_size": Vector2(560, 300), "feather": 105.0, "alpha": 0.76}
		"chain_memory_room":
			return {"half_size": Vector2(240, 145), "feather": 155.0, "alpha": 0.91}
	return {"half_size": _DARKNESS_VIEW_HALF_SIZE, "feather": _DARKNESS_FEATHER, "alpha": _DARKNESS_OUTER_COLOR.a}

func _setup_cave_rooms() -> void:
	var definitions: Array[Dictionary] = [
		{
			"id": "blue_lantern_entrance",
			"name": "蓝灯洞口",
			"landmark": "入口蓝晶、旧测绘石与第一盏安全灯",
			"challenge": "重燃主灯，停板辨认黑方迷道的落脚点",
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
			"name": "黑方迷道",
			"landmark": "方形灯域、双层符文与封闭伏击室",
			"challenge": "只依靠灯域符文识路，清除一次黑暗伏击",
			"challenge_flag": _DARK_AMBUSH_FLAG,
			"rect": Rect2(900, -180, 1300, 1630),
			"camera": Rect2(600, -180, 1900, 1460),
			"exits": [
				make_room_exit("maze_to_entrance", Vector2(900, 760), "left", "blue_lantern_entrance", "main"),
				make_room_exit("maze_upper_to_well", Vector2(2200, 520), "right", "broken_bridge_well", "branch", "上层稳路"),
				make_room_exit("maze_lower_to_well", Vector2(2200, 1060), "right", "broken_bridge_well", "branch", "下层危险捷径"),
				make_room_exit("maze_to_shaft", Vector2(2136,1090), "down", "inspection_walk", "branch"),
			],
		},
		{
			"id": "broken_bridge_well",
			"name": "碎桥深井",
			"landmark": "三段碎冰桥、深井锁链与上下双线",
			"challenge": "选择上层稳路或下层危险捷径，在白夜核心前重新合流",
			"challenge_flag": "",
			"rect": Rect2(2200, -180, 1100, 1630),
			"camera": Rect2(1850, -180, 1800, 1460),
			"exits": [
				make_room_exit("well_upper_to_maze", Vector2(2200, 520), "left", "black_square_maze", "branch", "上层稳路"),
				make_room_exit("well_lower_to_maze", Vector2(2200, 1060), "left", "black_square_maze", "branch", "下层危险捷径"),
				make_room_exit("well_to_core", Vector2(3300, 680), "right", "white_night_core_antechamber", "main"),
				make_room_exit("well_to_memory", Vector2(2380, 420), "up", "chain_memory_room", "ability", "卡宾"),
			],
		},
		{
			"id": "white_night_core_antechamber",
			"name": "白夜核心前庭",
			"landmark": "核心幽光、巨型锁链与门前补给",
			"challenge": "整理状态并读懂巨人为何压住锁链",
			"challenge_flag": _BOSS3_INTRO_SEEN_FLAG,
			"rect": Rect2(3300, -180, 300, 1630),
			"camera": Rect2(2900, -180, 1100, 1260),
			"exits": [
				make_room_exit("core_to_well", Vector2(3300, 680), "left", "broken_bridge_well", "main"),
				make_room_exit("core_to_giant", Vector2(3600, 760), "right", "giant_lock_room", "boss"),
				make_room_exit("core_to_skip", Vector2(3344,785), "down", "drumhouse", "shortcut", "", "ice_cave_drum_coupled"),
			],
		},
		{
			"id": "giant_lock_room",
			"name": "巨人锁室",
			"landmark": "第三锁链、白夜脉动与雪崩巨人竞技场",
			"challenge": "击败雪崩巨人，夺回卡宾切线",
			"challenge_flag": _BOSS3_DEFEATED_FLAG,
			"rect": Rect2(3600, -180, 1000, 1630),
			"camera": Rect2(3320, 120, 1280, 1040),
			"exits": [
				make_room_exit("giant_to_core", Vector2(3600, 760), "left", "white_night_core_antechamber", "boss"),
				make_room_exit("giant_to_peak", Vector2(4480, 780), "right", "snowy_peak", "portal", "击败雪崩巨人"),
			],
		},
		{
			"id": "chain_memory_room",
			"name": "锁链记忆室",
			"landmark": "回折冰槽、旧锁链图与师父行动记录",
			"challenge": "Boss3 后用卡宾穿过回折冰槽，取回师父的关键证据",
			"challenge_flag": _CHAIN_MEMORY_CACHE_FLAG,
			"rect": Rect2(2360, 150, 800, 360),
			"camera": Rect2(2100, 60, 1300, 900),
			"exits": [
				make_room_exit("memory_to_well", Vector2(2380, 420), "left", "broken_bridge_well", "ability", "卡宾"),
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
		{"id":"spillway_turn","name":"西井回水弯","landmark":"折返木槽与磨白的堰唇","challenge":"顺堰滑下，从矮跳台选上栈或河床",
		"rect":Rect2(350,1090,800,835),"camera":Rect2(190,730,1540,1050),
		"exits":[make_room_exit("spillway_to_entrance",Vector2(780,1090),"up","blue_lantern_entrance","branch"),
			make_room_exit("spillway_to_walk",Vector2(1150,1405),"right","inspection_walk","branch"),
			make_room_exit("spillway_to_river",Vector2(1150,1475),"right","buried_river","main")]},
		{"id":"inspection_walk","name":"量冰栈桥","landmark":"贯穿两层的配重井与铆钉尺","challenge":"在高架上寻找检修员的铁匣",
		"challenge_flag":"underice_inspection_box","rect":Rect2(1150,1090,1970,355),"camera":Rect2(780,800,2670,950),
		"exits":[make_room_exit("walk_to_spillway",Vector2(1150,1405),"left","spillway_turn","branch"),
			make_room_exit("walk_to_maze",Vector2(2136,1090),"up","black_square_maze","branch"),
			make_room_exit("walk_to_river",Vector2(2136,1445),"down","buried_river","branch"),
			make_room_exit("walk_to_drum",Vector2(3120,1415),"right","drumhouse","branch")]},
		{"id":"buried_river","name":"伏冰河床","landmark":"冰下绿水、滴泉和高架桥墩","challenge":"沿河床找滴泉，或从配重井返回碎冰桥",
		"rect":Rect2(1150,1445,1970,480),"camera":Rect2(760,1020,2710,850),
		"exits":[make_room_exit("river_to_spillway",Vector2(1150,1475),"left","spillway_turn","main"),
			make_room_exit("river_to_walk",Vector2(2136,1445),"up","inspection_walk","branch"),
			make_room_exit("river_to_drum",Vector2(3120,1490),"right","drumhouse","main")]},
		{"id":"drumhouse","name":"东井卷扬房","landmark":"铜轮、立井和绷紧的双股钢索","challenge":"在井底合闸，乘矿斗回白夜核心前庭",
		"challenge_flag":"ice_cave_drum_coupled","rect":Rect2(3120,1090,405,835),"camera":Rect2(2430,720,1420,1130),
		"exits":[make_room_exit("drum_to_walk",Vector2(3120,1415),"left","inspection_walk","branch"),
			make_room_exit("drum_to_river",Vector2(3120,1490),"left","buried_river","main"),
			make_room_exit("drum_to_foundry",Vector2(3510,1500),"right","chain_intake","branch"),
			make_room_exit("skip_to_core",Vector2(3344,1090),"up","white_night_core_antechamber","shortcut","","ice_cave_drum_coupled")]},
	])
	var rail_camera := Rect2(4100,900,2550,1010)
	definitions.append_array([
		{"id":"chain_intake","name":"卸链巷","landmark":"开在卷扬房下方的半扇拱门","challenge":"沿旧链槽避开缆轮车",
			"rect":Rect2(3525,1370,1135,540),"camera":Rect2(3100,1010,2090,900),"exits":[
			make_room_exit("intake_drum",Vector2(3525,1500),"left","drumhouse","main"),make_room_exit("intake_bed",Vector2(4660,1650),"right","die_bed","main")]},
		{"id":"die_bed","name":"冷模沟","landmark":"低处的量冰钳与上方的吊斗","challenge":"走下沟，或从西边跳上装料栈",
			"rect":Rect2(4660,1120,1990,790),"camera":rail_camera,"exits":[make_room_exit("bed_intake",Vector2(4660,1650),"left","chain_intake","main"),
			make_room_exit("bed_rail",Vector2(4690,1558),"up","stamp_walk","branch")]},
		{"id":"stamp_walk","name":"冲印长栈","landmark":"渡过冷模沟的吊斗与掌印模","challenge":"乘斗到对岸，在钟罩落地后取印",
			"challenge_flag":"foundry_third_impression","rect":Rect2(4690,1090,1810,481),"camera":rail_camera,"exits":[
			make_room_exit("walk_bed",Vector2(6495,1560),"down","die_bed","branch")]},
	])
	setup_map_rooms(definitions)

func _ensure_dark_ambush_layout() -> void:
	if has_node(_DARK_AMBUSH_LAYOUT_NAME):
		return
	var layout := Node2D.new()
	layout.name = _DARK_AMBUSH_LAYOUT_NAME
	add_child(layout)
	layout.add_child(_make_arena_static_rect(
		_DARK_AMBUSH_LEFT_GATE,
		Vector2(1190, 545),
		Vector2(38, 510),
		Color(0.22, 0.54, 0.78, 0.80),
		true
	))
	layout.add_child(_make_arena_static_rect(
		_DARK_AMBUSH_RIGHT_GATE,
		Vector2(1710, 545),
		Vector2(38, 510),
		Color(0.22, 0.54, 0.78, 0.80),
		true
	))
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

func _on_dark_ambush_trigger_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	# Spawning the ambushers also registers their physics shapes.
	start_dark_ambush.call_deferred()

func start_dark_ambush(persist_on_complete: bool = true, show_notification: bool = true) -> bool:
	if _dark_ambush_active or GameManager.has_story_flag(_DARK_AMBUSH_FLAG):
		return false
	_dark_ambush_active = true
	_dark_ambush_remaining = 2
	_dark_ambush_persist_on_complete = persist_on_complete
	_set_dark_ambush_locked(true)
	var trigger := _get_dark_ambush_trigger()
	if trigger != null:
		trigger.set_deferred("monitoring", false)
	for spawn_data in [
		["DarkAmbushCatLeft", Vector2(1320, 748), 1.0],
		["DarkAmbushCatRight", Vector2(1580, 748), -1.0],
	]:
		var cat := _ICE_CAT_SCENE.instantiate()
		cat.name = String(spawn_data[0])
		cat.global_position = spawn_data[1]
		cat.max_hp = 34
		cat.slash_damage = 6
		cat.pounce_damage = 8
		cat.exp_reward = 8
		cat.gold_min = 1
		cat.gold_max = 2
		cat.patrol_range = 95.0
		cat.detect_range = 230.0
		cat.defeated.connect(_on_dark_ambush_enemy_defeated, CONNECT_ONE_SHOT)
		add_child(cat)
		cat.set("_patrol_dir", int(spawn_data[2]))
	if show_notification:
		NotificationManager.show_item_acquired(
			"黑方迷道",
			"蓝灯骤暗，封冰在两侧合拢。先听脚步，再决定出手。"
		)
	return true

func _on_dark_ambush_enemy_defeated() -> void:
	if not _dark_ambush_active:
		return
	_dark_ambush_remaining = maxi(_dark_ambush_remaining - 1, 0)
	if _dark_ambush_remaining == 0:
		complete_dark_ambush(_dark_ambush_persist_on_complete)

func complete_dark_ambush(
	persist_progress: bool = true,
	show_notification: bool = true
) -> bool:
	if not _dark_ambush_active and GameManager.has_story_flag(_DARK_AMBUSH_FLAG):
		return false
	_dark_ambush_active = false
	_dark_ambush_remaining = 0
	GameManager.set_story_flag(_DARK_AMBUSH_FLAG, true)
	GameManager.add_gold(25)
	_set_dark_ambush_locked(false)
	if show_notification:
		NotificationManager.show_item_acquired(
			"灯域重新展开",
			"伏击室的封冰已经融开。\n+25 G"
		)
	if persist_progress:
		SaveSystem.save()
	return true

func _set_dark_ambush_locked(is_locked: bool) -> void:
	for gate_name in [_DARK_AMBUSH_LEFT_GATE, _DARK_AMBUSH_RIGHT_GATE]:
		var gate := get_node_or_null("%s/%s" % [_DARK_AMBUSH_LAYOUT_NAME, gate_name]) as StaticBody2D
		if gate == null:
			continue
		var shape := gate.get_node_or_null("Col") as CollisionShape2D
		if shape != null:
			shape.set_deferred("disabled", not is_locked)
		var visual := gate.get_node_or_null("Visual") as Polygon2D
		if visual != null:
			visual.visible = is_locked

func _get_dark_ambush_trigger() -> Area2D:
	return get_node_or_null("%s/%s" % [_DARK_AMBUSH_LAYOUT_NAME, _DARK_AMBUSH_TRIGGER]) as Area2D

func _ensure_chain_memory_room_geometry() -> void:
	if has_node("GeneratedChainMemoryRoom"):
		return
	var room := Node2D.new()
	room.name = "GeneratedChainMemoryRoom"
	add_child(room)
	room.add_child(_make_arena_static_rect(
		"ChainMemoryFloor",
		Vector2(2770, 500),
		Vector2(780, 24),
		Color(0.28, 0.52, 0.72, 0.96)
	))
	room.add_child(_make_arena_static_rect(
		"ChainMemoryCeiling",
		Vector2(2770, 165),
		Vector2(780, 30),
		Color(0.07, 0.14, 0.24, 0.98)
	))
	room.add_child(_make_arena_static_rect(
		"ChainMemoryBackWall",
		Vector2(3150, 335),
		Vector2(30, 350),
		Color(0.09, 0.20, 0.34, 0.98)
	))
	_MAP_VISUAL_HELPER.add_route_arch(
		room,
		"ChainMemoryArch",
		Vector2(2770, 488),
		620.0,
		250.0,
		Color(0.36, 0.62, 0.84, 0.40),
		-1
	)
	_MAP_VISUAL_HELPER.add_route_line(
		room,
		"CarvingMemoryLine",
		PackedVector2Array([
			Vector2(2400, 454), Vector2(2510, 420), Vector2(2630, 462),
			Vector2(2750, 410), Vector2(2880, 458), Vector2(3040, 432),
		]),
		Color(1.0, 0.74, 0.34, 0.48),
		3.0
	)

func _add_cave_rune_wayfinding() -> void:
	if has_node("GeneratedCaveRunes"):
		return
	var runes := Node2D.new()
	runes.name = "GeneratedCaveRunes"
	runes.z_index = 3
	add_child(runes)
	for rune_data in [
		["RuneEntry", Vector2(930, 744), Color(0.44, 0.88, 1.0, 0.88)],
		["RuneUpperA", Vector2(1280, 620), Color(0.70, 0.94, 1.0, 0.82)],
		["RuneUpperB", Vector2(2050, 474), Color(0.70, 0.94, 1.0, 0.82)],
		["RuneDeepA", Vector2(1260, 1030), Color(0.34, 0.68, 1.0, 0.82)],
		["RuneDeepB", Vector2(2450, 1030), Color(0.34, 0.68, 1.0, 0.82)],
		["RuneMerge", Vector2(3300, 646), Color(1.0, 0.80, 0.38, 0.90)],
	]:
		_MAP_VISUAL_HELPER.add_waypoint_diamond(
			runes,
			String(rune_data[0]),
			rune_data[1],
			rune_data[2],
			10.0
		)

func _ensure_boss3_arena_layout() -> void:
	if has_node(_BOSS3_ARENA_LAYOUT_NAME):
		return
	var arena := Node2D.new()
	arena.name = _BOSS3_ARENA_LAYOUT_NAME
	add_child(arena)

	arena.add_child(_make_arena_static_rect(
		"Boss3ArenaFloor",
		Vector2(4050.0, 800.0),
		Vector2(1100.0, 40.0),
		Color(0.16, 0.34, 0.54, 0.97)
	))
	arena.add_child(_make_arena_static_rect(
		_BOSS3_ARENA_GATE_NAME,
		Vector2(3520.0, 670.0),
		Vector2(54.0, 300.0),
		Color(0.26, 0.58, 0.86, 0.76),
		true
	))
	_add_boss3_arena_trigger(arena)
	_add_boss3_arena_visuals(arena)

func _make_arena_static_rect(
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
	visual.z_index = 2 if node_name == _BOSS3_ARENA_GATE_NAME else -1
	body.add_child(visual)
	return body

func _add_boss3_arena_trigger(arena: Node) -> void:
	var trigger := Area2D.new()
	trigger.name = _BOSS3_ARENA_TRIGGER_NAME
	trigger.position = Vector2(3640.0, 708.0)
	trigger.collision_layer = 0
	trigger.set_collision_mask_value(1, false)
	trigger.set_collision_mask_value(2, true)

	var collision := CollisionShape2D.new()
	collision.name = "CollisionShape2D"
	var shape := RectangleShape2D.new()
	shape.size = Vector2(120.0, 210.0)
	collision.shape = shape
	trigger.add_child(collision)
	trigger.body_entered.connect(_on_boss3_arena_trigger_body_entered)
	arena.add_child(trigger)

func _add_boss3_arena_visuals(arena: Node) -> void:
	var masonry := Node2D.new()
	masonry.name = "ThirdLockFoundation"
	masonry.z_index = -2
	masonry.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	masonry.draw.connect(_draw_arena_foundation.bind(masonry))
	arena.add_child(masonry)
	var seal := Line2D.new()
	seal.name = "Boss3ArenaSealChains"
	seal.points = PackedVector2Array([
		Vector2(3520.0, 520.0),
		Vector2(3820.0, 620.0),
		Vector2(4120.0, 540.0),
		Vector2(4480.0, 620.0),
	])
	seal.width = 8.0
	seal.default_color = Color(0.48, 0.72, 0.92, 0.26)
	seal.z_index = -2
	arena.add_child(seal)

	_MAP_VISUAL_HELPER.add_route_arch(
		arena,
		"Boss3ArenaArch",
		Vector2(4070.0, 790.0),
		420.0,
		260.0,
		Color(0.20, 0.40, 0.62, 0.44),
		-2
	)

func _draw_arena_foundation(c: Node2D) -> void:
	var slab := PackedVector2Array([Vector2(3500,780),Vector2(4600,780),Vector2(4600,934),
		Vector2(4460,946),Vector2(4310,919),Vector2(4100,952),Vector2(3890,935),Vector2(3720,956),Vector2(3500,927)])
	var uv := PackedVector2Array()
	for p in slab: uv.append(p/Vector2(830,540))
	c.draw_colored_polygon(slab,Color("#7d969e"),uv,preload("res://assets/generated/terrain/cave_blue_wall_surface.png"))
	for x in range(3532,4580,120):
		var brace := PackedVector2Array([Vector2(x,811),Vector2(x+10,811),Vector2(x+27,873),Vector2(x+19,883)])
		c.draw_colored_polygon(brace,Color("#51636a"))
		c.draw_line(brace[0],brace[3],Color("#ac9d85"),2,true)
		c.draw_circle(Vector2(x+8,824),2,Color("#ccbaa2"))

func _on_boss3_arena_trigger_body_entered(body: Node) -> void:
	if not body.is_in_group("player") or GameManager.has_story_flag(_BOSS3_DEFEATED_FLAG):
		return
	_set_boss3_arena_locked(true)
	var trigger := _get_boss3_arena_trigger()
	if trigger != null:
		trigger.set_deferred("monitoring", false)
	_record_boss3_identity()
	if not GameManager.has_story_flag(_BOSS3_INTRO_SEEN_FLAG):
		GameManager.set_story_flag(_BOSS3_INTRO_SEEN_FLAG, true)
		if is_instance_valid(_boss3) and _boss3.has_method("play_narrative_intro_pose"):
			await _boss3.play_narrative_intro_pose()
		await SceneManager.show_story_quote(_BOSS3_INTRO_QUOTE, 5.0)

func _record_boss3_identity() -> void:
	StoryLogManager.record_entry(
		_BOSS3_IDENTITY_ENTRY_ID,
		"第三守锁者：奥尔玛",
		"雪崩巨人原是第三锁搬链者。他将地脉锁链绕过山腹支柱，用自己的重量替全队压住最深的裂口。",
		"雪崩巨人竞技场",
		"守锁者身份"
	)

func _configure_boss3_flow() -> void:
	if GameManager.has_story_flag(_BOSS3_DEFEATED_FLAG):
		if is_instance_valid(_boss3):
			_boss3.queue_free()
		_set_boss3_arena_locked(false)
		var trigger := _get_boss3_arena_trigger()
		if trigger != null:
			trigger.set_deferred("monitoring", false)
		_set_peak_portal_unlocked(true)
		return
	_set_boss3_arena_locked(false)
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
	if is_instance_valid(_portal_label):
		_portal_label.text = "► 前往雪山顶峰" if is_unlocked else "击败雪崩巨人后开启"

func _on_boss3_defeated() -> void:
	GameManager.set_story_flag(_BOSS3_DEFEATED_FLAG, true)
	_set_boss3_arena_locked(false)
	_set_peak_portal_unlocked(true)
	await SceneManager.show_story_quote(_BOSS3_DEFEAT_QUOTE, 5.0)

func _set_boss3_arena_locked(is_locked: bool) -> void:
	var gate := get_node_or_null("%s/%s" % [_BOSS3_ARENA_LAYOUT_NAME, _BOSS3_ARENA_GATE_NAME]) as StaticBody2D
	if gate == null:
		return
	var shape := gate.get_node_or_null("Col") as CollisionShape2D
	if shape != null:
		shape.set_deferred("disabled", not is_locked)
	var visual := gate.get_node_or_null("Visual") as Polygon2D
	if visual != null:
		visual.visible = is_locked

func _get_boss3_arena_trigger() -> Area2D:
	return get_node_or_null("%s/%s" % [_BOSS3_ARENA_LAYOUT_NAME, _BOSS3_ARENA_TRIGGER_NAME]) as Area2D
