extends Node2D

const MAP_SCENES: Array[String] = [
	"res://scenes/maps/IntroCabin.tscn",
	"res://scenes/maps/TestMap.tscn",
	"res://scenes/maps/GlacierMaze.tscn",
	"res://scenes/maps/BlizzardHighlands.tscn",
	"res://scenes/maps/IceCave.tscn",
	"res://scenes/maps/SnowyPeak.tscn",
	"res://scenes/maps/EndingVillage.tscn",
]

var _failures: Array[String] = []
var _snapshot: Dictionary = {}


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	_take_snapshot()
	_reset_test_state()
	_test_definitions_capacity_and_effects()
	_test_serialization_and_legacy_data()
	_test_room_effects()
	_test_story_log_and_unlock_chain()
	_test_oath_and_story_interfaces()
	_test_shop_and_hidden_challenge()
	_test_static_integration_contracts()
	_restore_snapshot()

	if _failures.is_empty():
		print("SNOW_OATH_STORY_AUDIT_OK")
		get_tree().quit(0)
		return
	for failure in _failures:
		push_error("SNOW_OATH_STORY_AUDIT: %s" % failure)
	get_tree().quit(1)


func _take_snapshot() -> void:
	_snapshot = {
		"evolution_count": GameManager.evolution_count,
		"story_flags": GameManager.story_flags.duplicate(true),
		"discovered_rooms": GameManager.discovered_rooms.duplicate(true),
		"gold": GameManager.gold,
		"player_hp": GameManager.player_hp,
		"player_max_hp": GameManager.player_max_hp,
		"story_log": StoryLogManager.serialize(),
		"snow_oaths": SnowOathManager.serialize(),
	}


func _reset_test_state() -> void:
	GameManager.evolution_count = 0
	GameManager.story_flags = {}
	GameManager.discovered_rooms = {}
	GameManager.gold = 0
	GameManager.player_max_hp = 100
	GameManager.player_hp = 100
	StoryLogManager.reset()
	SnowOathManager.reset()


func _restore_snapshot() -> void:
	GameManager.evolution_count = int(_snapshot.get("evolution_count", 0))
	GameManager.story_flags = _snapshot.get("story_flags", {}).duplicate(true)
	GameManager.discovered_rooms = _snapshot.get("discovered_rooms", {}).duplicate(true)
	GameManager.gold = int(_snapshot.get("gold", 0))
	GameManager.player_max_hp = int(_snapshot.get("player_max_hp", 100))
	GameManager.player_hp = int(_snapshot.get("player_hp", GameManager.player_max_hp))
	StoryLogManager.deserialize(_snapshot.get("story_log", {}))
	SnowOathManager.deserialize(_snapshot.get("snow_oaths", {}))


func _test_definitions_capacity_and_effects() -> void:
	var definitions := SnowOathManager.get_definitions()
	_expect(definitions.size() == 9, "there are exactly nine Snow Oath definitions")
	var ids: Dictionary = {}
	var costs := {
		"return_edge": 1,
		"light_snow_blade": 2,
		"long_slope_heart": 2,
		"ice_pulse_blade": 2,
		"frost_break_spike": 2,
		"nightwatch_warmth": 1,
		"pathfinding_bell": 1,
		"snow_lamp_wick": 1,
		"camp_return_rope": 2,
	}
	for definition in definitions:
		var oath_id := String(definition.get("id", ""))
		ids[oath_id] = true
		_expect(int(definition.get("cost", -1)) == int(costs.get(oath_id, -2)), "%s has its documented cost" % oath_id)
		_expect(not String(definition.get("source", "")).is_empty(), "%s displays an unlock source" % oath_id)
		_expect(not String(definition.get("description", "")).is_empty(), "%s displays exact effect text" % oath_id)
	_expect(ids.size() == 9, "Snow Oath ids are unique")

	for evolution in range(5):
		GameManager.evolution_count = evolution
		_expect(SnowOathManager.get_capacity() == mini(3 + evolution, 6), "capacity is %d after evolution %d" % [mini(3 + evolution, 6), evolution])
	GameManager.evolution_count = 0
	for oath_id in SnowOathManager.OATH_ORDER:
		_expect(SnowOathManager.unlock_oath(oath_id, false), "%s unlocks once" % oath_id)
		_expect(not SnowOathManager.unlock_oath(oath_id, false), "%s rejects duplicate unlock" % oath_id)

	_expect(SnowOathManager.set_loadout(["return_edge", "light_snow_blade"]), "a three-point loadout can be equipped")
	var previous_loadout := SnowOathManager.equipped_oaths.duplicate()
	_expect(not SnowOathManager.set_loadout(["light_snow_blade", "long_slope_heart"]), "an over-capacity loadout is rejected")
	_expect(SnowOathManager.equipped_oaths == previous_loadout, "over-capacity rejection keeps the previous loadout")
	_expect_close(SnowOathManager.get_turn_assist_multiplier(), 1.20, "return edge turn assist")
	_expect_close(SnowOathManager.get_hit_control_recovery_bonus(), 0.10, "return edge hurt-control bonus")
	_expect_close(SnowOathManager.get_snowflow_tier_one_ratio(), 0.54, "light snow blade tier-one ratio")
	_expect_close(SnowOathManager.get_snowflow_tier_two_ratio(), 0.80, "light snow blade tier-two ratio")

	GameManager.evolution_count = 3
	_expect(SnowOathManager.set_loadout(["long_slope_heart", "ice_pulse_blade", "frost_break_spike"]), "a six-point combat loadout can be equipped")
	_expect_close(SnowOathManager.get_downhill_accel_multiplier(), 1.12, "long slope downhill multiplier")
	_expect_close(SnowOathManager.get_tier_one_friction_multiplier(), 0.80, "long slope friction multiplier")
	_expect_close(SnowOathManager.get_snowflow_melee_multiplier(), 1.10, "ice pulse melee multiplier")
	_expect_close(SnowOathManager.get_third_hit_posture_multiplier(), 1.35, "frost break third-hit posture multiplier")

	_expect(SnowOathManager.set_loadout(["nightwatch_warmth", "pathfinding_bell", "snow_lamp_wick", "camp_return_rope"]), "a six-point exploration loadout can be equipped")
	_expect_close(SnowOathManager.get_room_clear_heal_ratio(), 0.08, "nightwatch room-clear heal")
	_expect(SnowOathManager.reveals_unknown_requirements(), "pathfinding bell reveals unknown requirements")
	_expect_close(SnowOathManager.get_hidden_pulse_radius(), 260.0, "snow lamp pulse radius")
	_expect(SnowOathManager.has_fall_rescue(), "camp rope enables fall rescue")

	_expect(SnowOathManager.set_loadout([]), "all oaths can be unequipped")
	_expect_close(SnowOathManager.get_turn_assist_multiplier(), 1.0, "unequip restores turn assist")
	_expect_close(SnowOathManager.get_snowflow_tier_one_ratio(), 0.60, "unequip restores tier-one ratio")
	_expect_close(SnowOathManager.get_snowflow_tier_two_ratio(), 0.85, "unequip restores tier-two ratio")
	_expect_close(SnowOathManager.get_downhill_accel_multiplier(), 1.0, "unequip restores downhill acceleration")
	_expect_close(SnowOathManager.get_tier_one_friction_multiplier(), 1.0, "unequip restores friction")
	_expect_close(SnowOathManager.get_snowflow_melee_multiplier(), 1.0, "unequip restores melee damage")
	_expect_close(SnowOathManager.get_room_clear_heal_ratio(), 0.0, "unequip restores room-clear healing")
	_expect(not SnowOathManager.reveals_unknown_requirements() and not SnowOathManager.has_fall_rescue(), "unequip restores exploration defaults")


func _test_serialization_and_legacy_data() -> void:
	GameManager.story_flags = {}
	GameManager.discovered_rooms = {}
	GameManager.evolution_count = 3
	SnowOathManager.reset()
	for oath_id in SnowOathManager.OATH_ORDER:
		SnowOathManager.unlock_oath(oath_id, false)
	SnowOathManager.set_loadout(["long_slope_heart", "ice_pulse_blade", "camp_return_rope"])
	SnowOathManager.cleared_room_rewards["scene::room"] = true
	SnowOathManager.room_rescue_used["scene::room"] = true
	var saved := SnowOathManager.serialize()
	SnowOathManager.reset()
	SnowOathManager.deserialize(saved)
	_expect(SnowOathManager.equipped_oaths == ["long_slope_heart", "ice_pulse_blade", "camp_return_rope"], "loadout survives serialization across death or map changes")
	_expect(bool(SnowOathManager.cleared_room_rewards.get("scene::room", false)), "room-clear rewards survive serialization")
	_expect(bool(SnowOathManager.room_rescue_used.get("scene::room", false)), "used rescue charges survive serialization")

	SnowOathManager.deserialize({})
	_expect(SnowOathManager.equipped_oaths.is_empty(), "an old save without snow_oaths loads safely")
	SnowOathManager.deserialize({
		"unlocked": {"return_edge": true, "unknown_oath": true},
		"equipped": ["return_edge", "return_edge", "unknown_oath"],
	})
	_expect(SnowOathManager.is_unlocked("return_edge") and SnowOathManager.equipped_oaths == ["return_edge"], "legacy dictionary unlocks normalize duplicates and unknown ids")


func _test_room_effects() -> void:
	GameManager.story_flags = {}
	GameManager.evolution_count = 3
	SnowOathManager.reset()
	SnowOathManager.unlock_oath("camp_return_rope", false)
	SnowOathManager.set_loadout(["camp_return_rope"])
	SnowOathManager.register_room_entry("res://audit.tscn", "audit_room", Vector2(420.0, 180.0))
	var first_rescue := SnowOathManager.try_consume_fall_rescue("res://audit.tscn", "audit_room")
	var second_rescue := SnowOathManager.try_consume_fall_rescue("res://audit.tscn", "audit_room")
	_expect(bool(first_rescue.get("success", false)) and first_rescue.get("position") == Vector2(420.0, 180.0), "camp rope returns to the current room entry")
	_expect(not bool(second_rescue.get("success", false)), "camp rope can trigger only once per room")
	SnowOathManager.reset_rest_charges()
	_expect(bool(SnowOathManager.try_consume_fall_rescue("res://audit.tscn", "audit_room").get("success", false)), "resting resets camp rope charges")

	SnowOathManager.reset()
	SnowOathManager.unlock_oath("nightwatch_warmth", false)
	SnowOathManager.set_loadout(["nightwatch_warmth"])
	GameManager.player_max_hp = 100
	GameManager.player_hp = 50
	_expect(SnowOathManager.claim_room_clear_heal("res://audit.tscn", "clear_room"), "nightwatch warmth claims the first room clear")
	_expect(GameManager.player_hp == 58, "nightwatch warmth heals exactly eight percent maximum health")
	_expect(not SnowOathManager.claim_room_clear_heal("res://audit.tscn", "clear_room") and GameManager.player_hp == 58, "nightwatch warmth does not repeat after re-entry")


func _test_story_log_and_unlock_chain() -> void:
	GameManager.story_flags = {}
	GameManager.discovered_rooms = {}
	StoryLogManager.reset()
	SnowOathManager.reset()
	_expect(StoryLogManager.record_entry("lockkeeper_first_archive", "第一档案", "第一锁内容", "冰川", "纸条", false), "the first lockkeeper record is logged")
	_expect(StoryLogManager.record_entry("lockkeeper_second_wind_rule", "第二档案", "第二锁内容", "高地", "纸条", false), "the second lockkeeper record is logged")
	_expect(not GameManager.has_story_flag("three_lockkeeper_records_complete"), "two records do not complete the lockkeeper set")
	_expect(StoryLogManager.record_entry("lockkeeper_third_chain_map", "第三档案", "第三锁内容", "冰窟", "纸条", false), "the third lockkeeper record is logged")
	_expect(GameManager.has_story_flag("three_lockkeeper_records_complete"), "three records complete the lockkeeper set")
	_expect(SnowOathManager.is_unlocked("nightwatch_warmth"), "three records unlock nightwatch warmth")
	_expect(not StoryLogManager.record_entry("lockkeeper_first_archive", "第一档案", "第一锁内容", "冰川", "纸条", false), "reading the same record twice is idempotent")
	_expect(StoryLogManager.get_read_count() == 3, "the story log keeps three unique entries")
	var serialized := StoryLogManager.serialize()
	StoryLogManager.reset()
	StoryLogManager.deserialize(serialized)
	_expect(StoryLogManager.get_read_count() == 3 and StoryLogManager.is_read("lockkeeper_third_chain_map"), "story entries survive serialization")

	var found_ids: Dictionary = {}
	var id_pattern := RegEx.new()
	id_pattern.compile('entry_id = "([^"]+)"')
	for scene_path in MAP_SCENES:
		var source := FileAccess.get_file_as_string(scene_path)
		for match_result in id_pattern.search_all(source):
			var entry_id := match_result.get_string(1)
			_expect(not found_ids.has(entry_id), "%s is a unique story entry id" % entry_id)
			found_ids[entry_id] = true
	_expect(found_ids.has("rescue_knot_sketch") and found_ids.has("rescue_village_reply"),"both bookend rooms have stable journal entries")
	for route: Dictionary in preload("res://scripts/systems/RescueRouteData.gd").ROUTES.values():
		var key := "rescue_%s_record" % route.id
		_expect(not found_ids.has(key),"rescue witness %s does not overwrite another note" % key)
		found_ids[key] = true
	_expect(found_ids.size() == 27, "twenty legacy entries, two bookends and five route records have unique ids")
	for required_id in StoryLogManager.LOCKKEEPER_RECORD_IDS:
		_expect(found_ids.has(required_id), "%s is placed in a map" % required_id)


func _test_oath_and_story_interfaces() -> void:
	GameManager.evolution_count = 0
	SnowOathManager.reset()
	for oath_id in SnowOathManager.OATH_ORDER:
		SnowOathManager.unlock_oath(oath_id, false)
	var oath_menu = (load("res://scenes/ui/SnowOathMenu.tscn") as PackedScene).instantiate()
	add_child(oath_menu)
	oath_menu.open_menu()
	oath_menu.toggle_pending_oath("light_snow_blade", true)
	oath_menu.toggle_pending_oath("long_slope_heart", true)
	_expect(oath_menu.get_pending_cost() == 4, "oath menu displays the pending over-capacity cost")
	_expect(oath_menu._confirm_button.disabled, "oath menu disables confirmation above capacity")
	_expect(not oath_menu.confirm_loadout(false), "oath menu cannot confirm above capacity")
	_expect(get_viewport().gui_get_focus_owner() != null, "oath menu gives focus to a controller-selectable row")
	oath_menu.close_menu()
	oath_menu.free()

	var note = (load("res://scenes/systems/PaperNote.tscn") as PackedScene).instantiate()
	note.entry_id = "audit_unread_note"
	note.entry_title = "审计纸条"
	note.log_source = "测试房间"
	note.note_text = "这是一条用于验证未读状态的记录。"
	add_child(note)
	_expect(note.is_unread(), "a new paper note reports unread for the snow lamp")
	note.mark_read(false)
	_expect(not note.is_unread(), "a read paper note stops the snow-lamp pulse")
	note.free()

	var story_log = (load("res://scenes/ui/StoryLog.tscn") as PackedScene).instantiate()
	add_child(story_log)
	story_log.open_log()
	_expect(story_log.get_visible_entry_ids().has("audit_unread_note"), "story log displays a read paper note after its scene unloads")
	_expect(story_log.get_visible_entry_ids().size() == StoryLogManager.get_read_count(), "story log list count matches persistent entries")
	story_log.close_log()
	story_log.free()


func _test_shop_and_hidden_challenge() -> void:
	GameManager.story_flags = {}
	GameManager.discovered_rooms = {}
	GameManager.gold = 100
	SnowOathManager.reset()
	GameManager.set_story_flag("boss1_defeated", true)
	var shop = (load("res://scenes/systems/Shop.tscn") as PackedScene).instantiate()
	shop.shop_role = 0
	add_child(shop)
	_expect(shop.purchase_ice_pulse_oath(false), "the glacier merchant sells ice pulse after Boss 1")
	_expect(GameManager.gold == 40, "ice pulse purchase costs exactly 60 gold")
	_expect(SnowOathManager.is_unlocked("ice_pulse_blade"), "ice pulse purchase unlocks its oath")
	_expect(not shop.purchase_ice_pulse_oath(false), "ice pulse cannot be purchased twice")
	shop.free()

	GameManager.story_flags = {}
	SnowOathManager.reset()
	var bear = (load("res://scenes/enemies/ArmoredIceBear.tscn") as PackedScene).instantiate()
	add_child(bear)
	bear.set_process(false)
	bear.set_physics_process(false)
	var states: Dictionary = bear.get_script().get_script_constant_map().get("State", {})
	bear._change_state(states.CHARGING)
	_expect(not bear.register_player_melee_hit(0.84, false), "bear challenge rejects snowflow below tier two")
	_expect(bear.register_player_melee_hit(0.85, false), "bear challenge accepts a tier-two melee interrupt")
	_expect(GameManager.has_story_flag("armored_bear_hidden_challenge_complete"), "bear challenge writes its persistent flag")
	_expect(SnowOathManager.is_unlocked("frost_break_spike"), "bear challenge unlocks frost break spike")

	GameManager.story_flags = {}
	SnowOathManager.reset()
	SnowOathManager.unlock_oath("light_snow_blade", false)
	_expect(SnowOathManager.set_loadout(["light_snow_blade"]), "equip the lower snowflow threshold")
	_expect(not bear.register_player_melee_hit(0.79, false), "light snow blade still needs tier two")
	_expect(bear.register_player_melee_hit(0.80, false), "the bear accepts the equipped tier-two threshold")
	_expect(not bear.register_player_melee_hit(1.0, false), "repeat hits cannot award the challenge again")
	bear.free()


func _test_static_integration_contracts() -> void:
	var save_source := FileAccess.get_file_as_string("res://autoload/SaveSystem.gd")
	_expect(save_source.contains('"snow_oaths": SnowOathManager.serialize()'), "SaveSystem writes Snow Oaths")
	_expect(save_source.contains('SnowOathManager.deserialize(data.get("snow_oaths", {}))'), "SaveSystem reads Snow Oaths with an old-save fallback")
	_expect(save_source.contains('"story_log": StoryLogManager.serialize()'), "SaveSystem writes the story log")
	_expect(save_source.contains('StoryLogManager.deserialize(data.get("story_log", {}))'), "SaveSystem reads the story log with an old-save fallback")
	var rest_source := FileAccess.get_file_as_string("res://scripts/ui/RestMenu.gd")
	_expect(rest_source.contains("open_oath_menu") and rest_source.contains("调整雪誓徽记"), "rest nodes expose Snow Oath adjustment")
	_expect(rest_source.contains("open_story_log") and rest_source.contains("翻阅手记"), "rest nodes expose the story log")
	var oath_menu_source := FileAccess.get_file_as_string("res://scripts/ui/SnowOathMenu.gd")
	_expect(not oath_menu_source.contains('is_action_pressed("open_'), "Snow Oath loadouts cannot be opened directly during play")
	var developer_source := FileAccess.get_file_as_string("res://autoload/TrailLab.gd")
	_expect(developer_source.contains("for oath_id in SnowOathManager.OATH_ORDER") and developer_source.contains("SnowOathManager.unlock_oath(oath_id, false)"), "developer full upgrade unlocks all nine oaths")
	var player_source := FileAccess.get_file_as_string("res://scripts/player/Player.gd")
	_expect(player_source.contains("SnowOathManager.get_snowflow_melee_multiplier() if snowflow_mult > 1.0 else 1.0"), "ice pulse never buffs low-speed melee")
	_expect(player_source.contains("_melee_chain_timer = 1.2") and player_source.contains("get_third_hit_posture_multiplier"), "frost break uses a 1.2-second three-hit chain")
	_expect(player_source.contains("ceil(float(GameManager.player_max_hp) * 0.35)"), "camp rope keeps exactly thirty-five percent health")


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)


func _expect_close(actual: float, expected: float, label: String) -> void:
	_expect(is_equal_approx(actual, expected), "%s expected %.2f, got %.2f" % [label, expected, actual])
