extends "res://scripts/systems/BaseMap.gd"
# 地下冰窟 — 极暗区域，深处有雪崩巨人（掉落卡宾技能）
# 主灯鼓励停板辨路；高级雪镜在移动时也能扩大视野。

const _MAP_VISUAL_HELPER := preload("res://scripts/systems/MapVisualHelper.gd")
const _MINER := preload("res://scenes/enemies/CinderMole.tscn")
const _CAVE_DARK_SURFACE := "res://assets/generated/terrain/cave_dark_labyrinth_surface.png"
const _CAVE_FOREGROUND_TEXTURE := "res://assets/generated/foregrounds/ice_cave_lantern_foreground.png"
const _MAP_WIDTH := 4600.0
const VISIBILITY_DARK_COLOR := Color(0.05, 0.08, 0.15, 1.0)  # 背景极暗色调
const _BOSS3_DEFEATED_FLAG := "boss3_defeated"
const _BOSS3_INTRO_SEEN_FLAG := "boss3_intro_seen"
const _BOSS3_INTRO_QUOTE := "锁链铆牌上只剩一个名字：奥尔玛，第三锁搬链者。\n胸炉点亮，绞鼓收链，铸锤随之落地，山腹里的白夜也随之呼吸。"
const _BOSS3_DEFEAT_QUOTE := "锁链落进新凿的槽。槽边一深一浅，是师父的板痕。\n原来她已经替守门人分走了重量。还差王冠那一头。"
const _BOSS3_IDENTITY_ENTRY_ID := "boss_identity_third_lock"
const _DARK_AMBUSH_FLAG := "ice_cave_dark_ambush_complete"
const _CHAIN_MEMORY_CACHE_FLAG := "hidden_cache_chain_memory"
const _LANES := preload("res://scripts/systems/EnemyCombatRules.gd")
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
const Sluice := preload("res://scripts/systems/MineSluice.gd")
const _DARK_AMBUSH_LAYOUT_NAME := "GeneratedDarkAmbush"
const _DARK_AMBUSH_LEFT_GATE := "DarkAmbushLeftGate"
const _DARK_AMBUSH_RIGHT_GATE := "DarkAmbushRightGate"
const _DARK_AMBUSH_TRIGGER := "DarkAmbushTrigger"
const _DARKNESS_SHADER_CODE := \
	"shader_type canvas_item;\n" + \
	"uniform vec2 center_uv = vec2(0.5, 0.5);\n" + \
	"uniform vec4 gates = vec4(0.0);\n" + \
	"uniform float lamplight = 0.0;\n" + \
	"uniform float lamp_radius = 97.0;\n" + \
	"uniform vec4 chime = vec4(0.0);\n" + \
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
	"	if (chime.w > 0.0) {\n" + \
	"		vec2 shaft = chime.xy - center;\n" + \
	"		float t = clamp(dot(pixel - center, shaft) / max(1.0, dot(shaft, shaft)), 0.0, 1.0);\n" + \
	"		float d = length(pixel - center - shaft * t);\n" + \
	"		darkness *= 1.0 - chime.w * (1.0 - smoothstep(chime.z * 0.42, chime.z, d));\n" + \
	"	}\n" + \
	"	if (lamplight > 0.0) {\n" + \
	"		vec2 stretch = vec2(1.0, 0.63);\n" + \
	"		float arch = min(length((pixel-gates.xy)*stretch), length((pixel-gates.zw)*stretch));\n" + \
	"		darkness *= 1.0 - lamplight * (1.0 - smoothstep(lamp_radius * 0.29, lamp_radius, arch));\n" + \
	"	}\n" + \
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
var _sluices: Array[Sluice] = []
var _dark_ambush_active := false
var _dark_ambush_remaining := 0
var _dark_ambush_persist_on_complete := true

func _ready() -> void:
	var migrated_rest := migrate_removed_rest_respawn(
		[Vector2(1760, 1026), Vector2(3300, 646)], ["SavePoint3", "SavePoint4"], 82.0
	)
	_upgrade_map_readability()
	add_child(preload("res://scripts/systems/ChainArchive.gd").new())
	const Span := preload("res://scripts/systems/TrailUnderpass.gd")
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
	super._ready()
	_setup_cave_rooms()
	_setup_noncombat_interaction()
	preload("res://scripts/systems/AlpineExposure.gd").install(self)
	_ensure_dark_ambush_layout()
	_configure_dark_ambush()
	_configure_boss3_flow()
	_ensure_cave_darkness_overlay()
	if migrated_rest:
		SaveSystem.save()

func _connect_mine_shelter() -> void:
	const Deck := preload("res://scripts/systems/SnowCrossing.gd")
	const Span := preload("res://scripts/systems/TrailUnderpass.gd")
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
	const Span := preload("res://scripts/systems/TrailUnderpass.gd")
	var top := Transform2D(0, Vector2.UP * (depth * 0.31 + 6.0))
	var bottom := Transform2D(0, Vector2.DOWN * depth * 0.69)
	Span.span(self, Span.FRINGE, top * edge, bottom * edge, -1, flip)

func _setup_noncombat_interaction() -> void:
	ensure_world_interaction({
		"name": "RelightBlueEntranceLantern",
		"id": "ice_cave_blue_lantern_relit",
		"position": Vector2(750, 698),
		"display_name": "蓝灯洞口主灯",
		"prompt": "重燃蓝灯",
		"completion": "刹住双板，蓝光会照亮落脚点，也能扰乱冰塔的追踪。",
		"style": 3,
	})

func _process(delta: float) -> void:
	super._process(delta)
	_darkness_time += delta
	var surveying := is_instance_valid(_player) and _player.is_on_floor() and absf(_player.velocity.x) < 65.0 and Input.is_action_pressed("brake")
	var lit := GameManager.has_story_flag("ice_cave_blue_lantern_relit")
	_lamp_focus = move_toward(_lamp_focus, 1.0 if surveying and lit else 0.0, delta * 2.5)
	_update_cave_darkness_overlay()

func blocks_turret_sight(_at: Vector2) -> bool:
	# A deliberate brake can break a tracking beam, but not a committed shot.
	return _lamp_focus >= 0.75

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

	for arch in [
		["EntryMouthArch", Vector2(500, 800), 190.0, 150.0],
		["DeepSeamArch", Vector2(2840, 1100), 240.0, 190.0],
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

	_MAP_VISUAL_HELPER.add_small_cairn(
		landmarks, "PeakExitCairn", Vector2(4350, 780), Color("#89a5ba"), 1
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

# Several trails can share a room. Only the strongest nearby tell on
# the skier's side of the snow can cut a path through the darkness.
func _active_resonance() -> Vector4:
	var best := 0.0
	var light := Vector4.ZERO
	for source in get_tree().get_nodes_in_group("enemy"):
		if not source.has_method("light_strength") or not is_ancestor_of(source): continue
		if not source.is_physics_processing() or not source.is_visible_in_tree(): continue
		var d: float = _player.global_position.distance_to(source.global_position)
		if d >= 485 or _LANES.get_spawn_room_id(source) != GameManager.current_room_id: continue
		var power: float = source.light_strength() * (1.0-smoothstep(356,485,d))
		var score := power * (1.0 - 0.25 * d / 485)
		if score <= best or not _LANES.share_lane(source,_player): continue
		var view := get_canvas_transform()
		var center: Vector2 = view * source.light_origin()
		light = Vector4(center.x,center.y,139.0*view.x.length(),power)
		best = score
	return light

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
	# Once through the threshold, both sides of the hammer sweep must be visible.
	var in_court := GameManager.current_room_id in ["chain_crucible","rescue_prism_works","rescue_cast_choir"]
	if in_court: center_uv = Vector2(0.5,0.5)
	_darkness_material.set_shader_parameter("center_uv", center_uv)
	_darkness_material.set_shader_parameter("viewport_size", viewport_size)
	_darkness_material.set_shader_parameter("chime", _active_resonance())
	var light := 0.0 if _sluices.is_empty() else _sluices[0].lowered
	if light > 0.0:
		var west := _sluices[0].light()
		var east := _sluices[1].light()
		_darkness_material.set_shader_parameter("gates", Vector4(west.x, west.y, east.x, east.y))
	_darkness_material.set_shader_parameter("lamplight", 0.86 * light)
	var profile := _get_darkness_profile()
	var half_size: Vector2 = profile["half_size"]
	if in_court: half_size = viewport_size * Vector2(0.46,0.40)
	if GameManager.current_room_id in ["chain_memory_room","stamp_walk","echo_vault"]:
		# Show the side fins before the lamp commits to its vertical strike.
		half_size = half_size.max(Vector2(245,228)*_player.get_node("Camera2D").zoom)
	if GameManager.current_room_id not in ["giant_lock_room", "chain_crucible"]:
		half_size += Vector2(86, 48) * _lamp_focus
		if EquipmentManager.has_equipment(EquipmentManager.Slot.GOGGLES, 2):
			half_size += Vector2(38, 20)
	_darkness_material.set_shader_parameter("half_size", half_size)
	_darkness_material.set_shader_parameter("feather", profile["feather"])
	var darkness_alpha: float = profile["alpha"]
	if GameManager.current_room_id == "rescue_prism_pass":
		darkness_alpha *= 0.52
	_darkness_material.set_shader_parameter(
		"darkness_color",
		Color(_DARKNESS_OUTER_COLOR.r, _DARKNESS_OUTER_COLOR.g, _DARKNESS_OUTER_COLOR.b, darkness_alpha)
	)

func _get_darkness_profile() -> Dictionary:
	if GameManager.current_room_id.begins_with("rescue_cast_"):
		return {"half_size":Vector2(376,205),"feather":206.0,"alpha":0.78}
	if _dark_ambush_active and GameManager.current_room_id == "black_square_maze":
		return {"half_size": Vector2(125, 84), "feather": 125.0, "alpha": 0.985}
	match GameManager.current_room_id:
		"rescue_prism_0", "rescue_prism_1", "rescue_prism_2":
			return {"half_size":Vector2(300,209),"feather":172.0,"alpha":0.88}
		"spillway_turn", "drumhouse": return {"half_size":Vector2(315,185),"feather":180.0,"alpha":0.88}
		"bell_hollow", "echo_vault": return {"half_size":Vector2(294,196),"feather":178.0,"alpha":0.88}
		"inspection_walk", "buried_river": return {"half_size":Vector2(295,193),"feather":165.0,"alpha":0.90}
		"rescue_echo_hall": return {"half_size":Vector2(232,148),"feather":145.0,"alpha":0.91}
		"rescue_echo_loft", "rescue_echo_back_ledge": return {"half_size":Vector2(310,184),"feather":168.0,"alpha":0.83}
		"blue_lantern_entrance":
			return {"half_size": Vector2(270, 170), "feather": 170.0, "alpha": 0.88}
		"black_square_maze":
			return {"half_size": Vector2(150, 100), "feather": 150.0, "alpha": 0.97}
		"broken_bridge_well":
			return {"half_size": Vector2(190, 125), "feather": 165.0, "alpha": 0.95}
		"white_night_core_antechamber":
			return {"half_size": Vector2(250, 155), "feather": 175.0, "alpha": 0.90}
		"chain_crucible", "giant_lock_room":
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
			"camera": Rect2(430, -180, 2310, 1460),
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
			"camera": Rect2(1680, -180, 2150, 1460),
			"exits": [
				make_room_exit("well_upper_to_maze", Vector2(2200, 520), "left", "black_square_maze", "branch", "上层稳路"),
				make_room_exit("well_lower_to_maze", Vector2(2200, 1060), "left", "black_square_maze", "branch", "下层危险捷径"),
				make_room_exit("well_to_core", Vector2(3300, 680), "right", "white_night_core_antechamber", "main"),
				make_room_exit("well_to_memory", Vector2(2350, 488), "right", "chain_memory_room", "ability", "卡宾"),
			],
		},
		{
			"id": "white_night_core_antechamber",
			"name": "白夜核心前庭",
			"landmark": "核心幽光、巨型锁链与门前补给",
			"challenge": "整理状态并读懂巨人为何压住锁链",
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
			"name": "巨人锁室",
			"landmark": "第三锁链、白夜脉动与雪崩巨人竞技场",
			"challenge": "击败雪崩巨人，夺回卡宾切线",
			"challenge_flag": _BOSS3_DEFEATED_FLAG,
			"rect": Rect2(3600, -180, 1100, 1630),
			"camera": Rect2(3090, 120, 1610, 1040),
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
	var rail_camera := Rect2(4100,900,4390,1010)
	definitions.append_array([
		{"id":"chain_intake","name":"卸链巷","landmark":"开在卷扬房下方的半扇拱门","challenge":"沿旧链槽越过凿冰钟的落点",
			"rect":Rect2(3525,1370,1135,540),"camera":Rect2(3100,1010,2090,900),"exits":[
			make_room_exit("intake_drum",Vector2(3525,1500),"left","drumhouse","main"),make_room_exit("intake_bed",Vector2(4660,1650),"right","die_bed","main")]},
		{"id":"die_bed","name":"冷模沟","landmark":"下沟的鸣晶甲与上方的吊斗","challenge":"走下沟，或从西边跳上装料栈",
			"rect":Rect2(4660,1120,1990,790),"camera":rail_camera,"exits":[make_room_exit("bed_intake",Vector2(4660,1650),"left","chain_intake","main"),
			make_room_exit("bed_rail",Vector2(4760,1549),"up","stamp_walk","branch"),
			make_room_exit("bed_hollow",Vector2(6650,1619),"right","bell_hollow","branch")]},
		{"id":"stamp_walk","name":"冲印长栈","landmark":"渡过冷模沟的吊斗与掌印模","challenge":"乘斗到对岸，在钟罩落地后取印",
			"challenge_flag":"foundry_third_impression","rect":Rect2(4690,1020,1635,553),"camera":rail_camera,
			"outline":PackedVector2Array([Vector2(4690,1020),Vector2(6325,1020),Vector2(6325,1530),
				Vector2(6080,1440),Vector2(5130,1475),Vector2(4920,1560),Vector2(4690,1573)]),"exits":[
			make_room_exit("walk_bed",Vector2(6325,1518),"down","die_bed","branch")]},
		{"id":"bell_hollow","name":"听冰槽","landmark":"悬铃和垂到槽底的旧矿斗","challenge":"放轻板声，在东端乘斗",
			"rect":Rect2(6650,1408,1840,502),"camera":rail_camera,"exits":[
			make_room_exit("hollow_bed",Vector2(6650,1619),"left","die_bed","branch"),
			make_room_exit("hollow_vault",Vector2(8276,1684),"up","echo_vault","branch")]},
		{"id":"echo_vault","name":"回声穹桥","landmark":"冰晶拱顶与铸锤","challenge":"沿穹桥找回矿班的音叉",
			"challenge_flag":"foundry_return_chime","rect":Rect2(6650,700,1840,708),"camera":rail_camera,"exits":[
			make_room_exit("vault_hollow",Vector2(8060,1250),"down","bell_hollow","branch"),
			make_room_exit("vault_bed",Vector2(6650,1330),"left","die_bed","branch")]},
	])
	preload("res://scripts/systems/KeeperChamber.gd").install(self,definitions,"IceCave")
	preload("res://scripts/systems/CastingCanal.gd").new().build(self,definitions)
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

func _on_dark_ambush_trigger_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	# Spawning the ambushers also registers their physics shapes.
	# The room title already introduces the encounter. Keep the reward notice only.
	start_dark_ambush.call_deferred(true, false)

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
	if show_notification:
		NotificationManager.show_item_acquired(
			"黑方迷道",
			"两边的绞闸落下了。"
		)
	return true

func _on_dark_ambush_enemy_defeated() -> void:
	if not _dark_ambush_active:
		return
	_dark_ambush_remaining = maxi(_dark_ambush_remaining - 1, 0)
	if _dark_ambush_remaining == 0:
		complete_dark_ambush(_dark_ambush_persist_on_complete)
		SoundManager.play_ice_crack()
	else:
		_set_dark_ambush_locked(true)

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
	_vent_melt_shaft.call_deferred()
	if show_notification:
		NotificationManager.show_item_acquired(
			"矿闸升起", "+25 G"
		)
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
		if is_instance_valid(_boss3) and _boss3.has_method("play_narrative_intro_pose"):
			await _boss3.play_narrative_intro_pose()

func _record_boss3_identity() -> void:
	StoryLogManager.record_entry(
		_BOSS3_IDENTITY_ENTRY_ID,
		"第三守锁者：奥尔玛",
		"雪崩巨人原是第三锁搬链者。他将地脉锁链绕过山腹支柱，用自己的重量替全队压住最深的裂口。" + "\n\n" + _BOSS3_INTRO_QUOTE,
		"雪崩巨人竞技场",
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
	if is_instance_valid(_portal_label):
		_portal_label.text = "► 前往雪山顶峰" if is_unlocked else "击败雪崩巨人后开启"

func _on_boss3_defeated() -> void:
	GameManager.set_story_flag(_BOSS3_DEFEATED_FLAG, true)
	_set_peak_portal_unlocked(true)
	StoryLogManager.add_postscript(_BOSS3_IDENTITY_ENTRY_ID,_BOSS3_DEFEAT_QUOTE)
	SaveSystem.save()
