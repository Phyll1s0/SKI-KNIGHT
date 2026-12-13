extends Node2D

const MAP_SCENES: Array[String] = [
	"res://scenes/maps/TestMap.tscn",
	"res://scenes/maps/GlacierMaze.tscn",
	"res://scenes/maps/BlizzardHighlands.tscn",
	"res://scenes/maps/IceCave.tscn",
	"res://scenes/maps/SnowyPeak.tscn",
]
const BOSS_SCENES: Array[Dictionary] = [
	{"path": "res://scenes/enemies/IceLynx.tscn", "marker": "NarrativeScratchMarks"},
	{"path": "res://scenes/enemies/FrozenGuard.tscn", "marker": "NarrativeGateSeal"},
	{"path": "res://scenes/enemies/AvalancheGiant.tscn", "marker": "NarrativeChains"},
	{"path": "res://scenes/enemies/SnowKing.tscn", "marker": "NarrativeCrownRift"},
]

var _failures: Array[String] = []
var _snapshot: Dictionary = {}


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	_take_snapshot()
	_reset_test_state()
	_test_mentor_action_line()
	_test_lockkeeper_identity_line()
	await _test_boss_intro_actions()
	_test_ending_responses()
	_test_final_gate_contract()
	_restore_snapshot()
	if _failures.is_empty():
		print("NARRATIVE_FLOW_AUDIT_OK")
		get_tree().quit(0)
		return
	for failure in _failures:
		push_error("NARRATIVE_FLOW_AUDIT: %s" % failure)
	get_tree().quit(1)


func _take_snapshot() -> void:
	_snapshot = {
		"story_flags": GameManager.story_flags.duplicate(true),
		"story_log": StoryLogManager.serialize(),
	}


func _reset_test_state() -> void:
	GameManager.story_flags = {}
	StoryLogManager.reset()


func _restore_snapshot() -> void:
	GameManager.story_flags = _snapshot.get("story_flags", {}).duplicate(true)
	StoryLogManager.deserialize(_snapshot.get("story_log", {}))


func _test_mentor_action_line() -> void:
	var placed_ids := _get_placed_entry_ids()
	for entry_id in StoryLogManager.MENTOR_ACTION_IDS:
		_expect(placed_ids.has(entry_id), "%s is placed as a mentor action in one of the five acts" % entry_id)
	for index in range(StoryLogManager.MENTOR_ACTION_IDS.size() - 1):
		var entry_id: String = StoryLogManager.MENTOR_ACTION_IDS[index]
		StoryLogManager.record_entry(entry_id, "行动 %d" % index, "师父行动证据", "审计", "师父行动", false)
	_expect(not GameManager.has_story_flag(StoryLogManager.MENTOR_ACTION_COMPLETE_FLAG), "four mentor actions do not complete the five-act line")
	var final_id: String = String(StoryLogManager.MENTOR_ACTION_IDS.back())
	StoryLogManager.record_entry(final_id, "第五幕行动", "师父折返留下归路", "雪山顶峰", "师父行动", false)
	_expect(GameManager.has_story_flag(StoryLogManager.MENTOR_ACTION_COMPLETE_FLAG), "all five mentor actions complete the line")


func _test_lockkeeper_identity_line() -> void:
	for index in range(StoryLogManager.BOSS_IDENTITY_IDS.size()):
		var entry_id: String = StoryLogManager.BOSS_IDENTITY_IDS[index]
		StoryLogManager.record_entry(entry_id, "守锁者 %d" % index, "身份线索", "Boss 场", "守锁者身份", false)
	_expect(GameManager.has_story_flag(StoryLogManager.BOSS_IDENTITY_COMPLETE_FLAG), "three Boss identity clues complete their collection")
	var map_sources := ""
	for scene_path in MAP_SCENES:
		map_sources += FileAccess.get_file_as_string(scene_path.replace("scenes/maps", "scripts/systems").replace(".tscn", ".gd"))
	for entry_id in StoryLogManager.BOSS_IDENTITY_IDS:
		_expect(map_sources.contains(entry_id), "%s is recorded by its Boss arena" % entry_id)


func _test_boss_intro_actions() -> void:
	for definition in BOSS_SCENES:
		var scene := load(String(definition.get("path", ""))) as PackedScene
		_expect(scene != null, "%s loads" % definition.get("path", ""))
		if scene == null:
			continue
		var boss := scene.instantiate()
		add_child(boss)
		boss.set_physics_process(false)
		_expect(boss.has_method("play_narrative_intro_pose"), "%s exposes a narrative intro action" % boss.name)
		if boss.has_method("play_narrative_intro_pose"):
			var paint := boss.get_node("Sprite2D") as Sprite2D
			var frames := {}
			paint.frame_changed.connect(func(): frames[paint.frame] = true)
			await boss.play_narrative_intro_pose()
			_expect(frames.size() >= 8 and paint.flip_h and paint.frame == 0,
				"%s faces the entrance, moves through registered poses and settles" % boss.name)
			_expect(not boss.counter_open, "%s does not offer a counter for entering the room" % boss.name)
			var imprint := boss.get_node_or_null(String(definition.get("marker", ""))) as Node2D
			_expect(is_instance_valid(imprint), "%s creates its unique pre-fight visual" % boss.name)
			if is_instance_valid(imprint):
				var anchor := imprint.global_position
				boss.position += Vector2(155,-75)
				await get_tree().process_frame
				_expect(imprint.global_position.is_equal_approx(anchor),"%s leaves the mark in the arena" % boss.name)
				await get_tree().create_timer(1.05).timeout
				_expect(not is_instance_valid(imprint),"%s clears its opening before combat" % boss.name)
		boss.queue_free()
		await get_tree().process_frame


func _test_ending_responses() -> void:
	var npc_scene := load("res://scenes/systems/EndingNpc.tscn") as PackedScene
	var npc := npc_scene.instantiate()
	npc.dialogue_text = "基础对白"
	npc.response_flag = "audit_collection_complete"
	npc.response_dialogue = "收集回应对白"
	add_child(npc)
	_expect(npc.get_resolved_dialogue() == "基础对白", "ending NPC uses its base response before collection")
	GameManager.set_story_flag("audit_collection_complete", true)
	_expect(npc.get_resolved_dialogue() == "收集回应对白", "ending NPC responds to a completed collection")
	npc.queue_free()
	var village_scene := FileAccess.get_file_as_string("res://scenes/maps/EndingVillage.tscn")
	for flag_name in ["mentor_action_line_complete", "three_lockkeeper_records_complete", "hidden_cache_trail_complete"]:
		_expect(village_scene.contains(flag_name), "ending village has a response for %s" % flag_name)
	_expect(village_scene.contains("MentorLantern") and village_scene.contains("LockkeeperMemorial"), "ending village changes visually for narrative collections")


func _test_final_gate_contract() -> void:
	var peak_source := FileAccess.get_file_as_string("res://scripts/systems/SnowyPeak.gd")
	var victory_source := FileAccess.get_file_as_string("res://scripts/ui/Victory.gd")
	_expect(peak_source.contains("最后一扇门") and peak_source.contains("snow_king_last_gate_identity"), "the final arena explicitly reveals the King as the last gate")
	_expect(peak_source.contains("_lock_final_boss_arena") and peak_source.contains("_FINAL_EXIT_GATE_NAME"), "the final arena locks both escape directions")
	_expect(victory_source.contains("final_boss_remnant_cg.png") and victory_source.contains("EndingVillage.tscn"), "victory CG leads into the responsive ending village")


func _get_placed_entry_ids() -> Dictionary:
	var result: Dictionary = {}
	var pattern := RegEx.new()
	pattern.compile('entry_id = "([^"]+)"')
	for scene_path in MAP_SCENES:
		for match_result in pattern.search_all(FileAccess.get_file_as_string(scene_path)):
			result[match_result.get_string(1)] = true
	return result


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)
