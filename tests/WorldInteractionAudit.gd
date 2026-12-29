extends Node2D

const WORLD_INTERACTION_SCENE := preload("res://scenes/systems/WorldInteraction.tscn")
const CABLE_CAR_SCENE := preload("res://scenes/systems/CableCar.tscn")
const MAP_INTERACTIONS := [
	{
		"scene": "res://scenes/maps/TestMap.tscn",
		"node": "RepairFirstLockRouteMarker",
		"id": "entry_route_marker_repaired",
		"style": 0,
	},
	{
		"scene": "res://scenes/maps/GlacierMaze.tscn",
		"node": "LightMeltCampBeacon",
		"id": "glacier_melt_beacon_lit",
		"style": 1,
	},
	{
		"scene": "res://scenes/maps/BlizzardHighlands.tscn",
		"node": "CalibrateWatchtowerWindVane",
		"id": "highland_wind_vane_calibrated",
		"style": 2,
	},
	{
		"scene": "res://scenes/maps/IceCave.tscn",
		"node": "RelightBlueEntranceLantern",
		"id": "ice_cave_blue_lantern_relit",
		"style": 3,
	},
	{
		"scene": "res://scenes/maps/SnowyPeak.tscn",
		"node": "StartDescentCableWinch",
		"id": "summit_cable_winch_started",
		"style": 4,
	},
]

var _failures: Array[String] = []
var _old_story_flags: Dictionary = {}
var _old_gold := 0
var _old_hp := 0
var _old_max_hp := 0
var _old_oaths: Dictionary = {}


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	_old_story_flags = GameManager.story_flags.duplicate(true)
	_old_gold = GameManager.gold
	_old_hp = GameManager.player_hp
	_old_max_hp = GameManager.player_max_hp
	_old_oaths = SnowOathManager.serialize()
	GameManager.story_flags = {}
	GameManager.gold = 0
	GameManager.player_max_hp = 100
	GameManager.player_hp = 40
	SnowOathManager.reset()
	_test_map_placements()
	_test_interaction_persistence_and_reward()
	_test_blue_lantern_oath_unlock()
	_test_cable_winch_activation()
	_test_tunnel_pair()
	_restore_state()
	if _failures.is_empty():
		print("WORLD_INTERACTION_AUDIT_OK")
		get_tree().quit(0)
		return
	for failure in _failures:
		push_error("WORLD_INTERACTION_AUDIT: %s" % failure)
	get_tree().quit(1)


func _test_map_placements() -> void:
	var styles: Dictionary = {}
	var ids: Dictionary = {}
	for expected in MAP_INTERACTIONS:
		var scene := load(String(expected["scene"])) as PackedScene
		_expect(scene != null, "%s map scene loads" % String(expected["scene"]).get_file())
		if scene == null:
			continue
		var map = scene.instantiate()
		map._setup_noncombat_interaction()
		var interaction := map.get_node_or_null(String(expected["node"])) as WorldInteraction
		_expect(interaction != null, "%s places its named non-combat interaction" % String(expected["scene"]).get_file())
		if interaction != null:
			_expect(interaction.interaction_id == String(expected["id"]), "%s uses a stable completion flag" % interaction.name)
			_expect(interaction.visual_style == int(expected["style"]), "%s uses its region-specific object silhouette" % interaction.name)
			_expect(not interaction.completion_text.strip_edges().is_empty(), "%s has a visible world result" % interaction.name)
			styles[interaction.visual_style] = true
			ids[interaction.interaction_id] = true
		_test_region_rules(map)
		map.free()
	_expect(styles.size() == 5, "the five regions use five distinct non-combat object styles")
	_expect(ids.size() == 5, "the five interactions use five unique persistent flags")


func _test_region_rules(map: Node) -> void:
	match map.encounter_chapter:
		2:
			var tower = map.get_node("Turret2")
			tower._apply_stage_scaling() # This placement check runs outside the scene tree.
			var cold: float = tower._reload_delay()
			GameManager.story_flags["glacier_melt_beacon_lit"] = true
			_expect(tower._reload_delay() > cold, "a lit beacon delays refreezing")
			GameManager.story_flags.erase("glacier_melt_beacon_lit")
		3:
			var kite = map.get_node("VaneKite")
			_expect(not kite.sheltered(Vector2(1400,600)), "a skier on the crest is exposed")
			_expect(kite.sheltered(Vector2(950,750)), "a lee bank blocks the kite's gust")
		4:
			var press = map.get_node("InspectionPress")
			_expect(not press._blinded(), "the press can register a passing rider")
			map._lamp_focus = 1.0
			_expect(press._blinded(), "a focused blue lamp breaks tracking")
		5:
			var lift = map.get_node("CableCar1")
			var shelf = map.get_node("ShelfA")
			var deck_end: Vector2 = lift.position + lift.travel_offset + lift.get_node("Col").shape.size * Vector2(0.5, -0.5)
			_expect(deck_end.is_equal_approx(shelf.position + shelf.profile[0]), "west lift docks flush with the shelf")
			var east = map.get_node("CableCar2")
			var winch := map.get_node("StartDescentCableWinch") as WorldInteraction
			var crest := map.get_node("CrestCableWinch") as WorldInteraction
			_expect(crest.interaction_id == winch.interaction_id, "one circuit on either side of the court")
			for lever in [crest,winch]:
				map.remove_child(lever)
				add_child(lever)
			for first in [crest,winch]:
				var second := winch if first == crest else crest
				_expect(first.interact(false,false) and second.is_completed() and not second.interact(false,false),
					"both handles turn together and cannot pay twice")
				for lever in [first,second]:
					_expect(lever._visual_root.material.get_shader_parameter("pull") == 1.0, "both cranks hold the released angle")
				GameManager.set_story_flag(winch.interaction_id,false)
				_expect(first._visual_root.material.get_shader_parameter("pull") == 0.0, "reset returns the handle")
			crest.free()
			_expect(lift.activation_flag == winch.interaction_id and east.activation_flag == winch.interaction_id,
				"both summit cable cars require the master winch")
			var stop: Vector2 = east.position + east.travel_offset
			_expect((stop + Vector2(100,-10)).is_equal_approx(map.get_node("ShelfB").position), "east lift docks at the upper crossing")
			winch.free()

func _test_interaction_persistence_and_reward() -> void:
	var interaction := WORLD_INTERACTION_SCENE.instantiate() as WorldInteraction
	interaction.interaction_id = "audit_world_interaction"
	interaction.display_name = "审计设施"
	interaction.completion_text = "设施已改变。"
	interaction.visual_style = 1
	interaction.gold_reward = 20
	interaction.heal_ratio = 0.10
	add_child(interaction)
	interaction.set_process(false)
	var flame := interaction.get_node("WorldObject/Flame") as Sprite2D
	_expect(flame.texture != null and not flame.visible, "coals are cold before the repair")
	_expect(interaction.interact(false, false), "a new world interaction completes once")
	_expect(flame.visible, "the campfire lights after repair")
	_expect(GameManager.has_story_flag("audit_world_interaction"), "world interaction writes its story flag")
	_expect(GameManager.gold == 20 and GameManager.player_hp == 50, "world interaction applies its configured reward exactly once")
	_expect(interaction.is_completed(), "world interaction exposes its completed state")
	_expect(not interaction.interact(false, false), "a completed world interaction cannot reward twice")
	_expect(GameManager.gold == 20 and GameManager.player_hp == 50, "duplicate interaction does not duplicate rewards")
	interaction.free()


func _test_blue_lantern_oath_unlock() -> void:
	GameManager.story_flags.erase("ice_cave_blue_lantern_relit")
	SnowOathManager.reset()
	var lantern := WORLD_INTERACTION_SCENE.instantiate() as WorldInteraction
	lantern.interaction_id = "ice_cave_blue_lantern_relit"
	lantern.visual_style = 3
	add_child(lantern)
	lantern.set_process(false)
	var glass := lantern.get_node("WorldObject") as Sprite2D
	var reflection := lantern.get_node("IceReflection") as PointLight2D
	_expect(glass.material != null, "cold glass masks the blue lamp before activation")
	_expect(not reflection.enabled, "an unlit lantern casts no light on the snow")
	lantern.interact(false, false)
	_expect(glass.material == null, "lighting the cave restores the luminous glass")
	_expect(reflection.enabled and reflection.range_z_min > glass.z_index,
		"the lit beacon catches the snow without bleaching its own glass")
	_expect(SnowOathManager.is_unlocked("snow_lamp_wick"), "relighting the cave entrance lamp unlocks snow lamp wick")
	lantern.free()
	var restored := WORLD_INTERACTION_SCENE.instantiate() as WorldInteraction
	restored.interaction_id = "ice_cave_blue_lantern_relit"
	restored.visual_style = 3
	add_child(restored)
	_expect(restored.get_node("IceReflection").enabled and restored.get_node("WorldObject").material == null,
		"the lit beacon and its reflection return together on re-entry")
	restored.free()


func _test_cable_winch_activation() -> void:
	GameManager.story_flags.erase("summit_cable_winch_started")
	var cable := CABLE_CAR_SCENE.instantiate()
	cable.activation_flag = "summit_cable_winch_started"
	cable.scale.x = 0.3
	cable.travel_offset = Vector2(210, -270)
	add_child(cable)
	var rig := cable.get_node("LiftTrack") as Node2D
	var posts := rig.get_children()
	var span: Vector2 = posts[1].global_position - posts[0].global_position
	_expect(span.is_equal_approx(cable.travel_offset), "lift terminals span the real track even on a narrow deck")
	var anchor := rig.global_position
	cable.sync_to_physics = false
	cable.position += cable.travel_offset
	_expect(rig.global_position.is_equal_approx(anchor) and cable.get_node("Hanger").global_position.is_equal_approx(anchor + span),
			"terminals stay fixed while the suspension follows the deck")
	cable.set_physics_process(false)
	var deck := cable.get_node("Visual") as Sprite2D
	var deck_top := deck.position.y + deck.get_rect().position.y * deck.scale.y
	_expect(absf(deck_top + cable.get_node("Col").shape.size.y * 0.5) <= 2.0, "snowy deck follows its collision surface")
	_expect(not cable.is_active(), "summit cable cars wait while the master winch is off")
	GameManager.set_story_flag("summit_cable_winch_started", true)
	_expect(cable.is_active(), "starting the master winch activates summit cable cars immediately")
	cable.free()


func _test_tunnel_pair() -> void:
	var scene := preload("res://scenes/systems/RoomShortcut.tscn")
	var entry := scene.instantiate() as RoomShortcut
	var exit := scene.instantiate() as RoomShortcut
	for door in [entry, exit]:
		door.shortcut_flag = "audit_watchtower_tunnel"
		add_child(door)
		_expect(door.seal_visual.visible, "a locked tunnel shows packed ice")
	entry.can_unlock_here = true
	_expect(not exit.try_unlock_shortcut(false, false), "the return cannot bypass the seal")
	_expect(entry.try_unlock_shortcut(false, false), "the frontcourt opens the passage")
	_expect(not entry.seal_visual.visible and not exit.seal_visual.visible, "both views clear together")
	_expect(entry.prompt_label.text == exit.prompt_label.text, "both ends offer travel immediately")
	entry.free()
	exit.free()

func _restore_state() -> void:
	GameManager.story_flags = _old_story_flags.duplicate(true)
	GameManager.gold = _old_gold
	GameManager.player_hp = _old_hp
	GameManager.player_max_hp = _old_max_hp
	SnowOathManager.deserialize(_old_oaths)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)
