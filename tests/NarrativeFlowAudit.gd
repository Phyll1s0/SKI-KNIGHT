extends Node2D

const MAP_SCENES: Array[String] = [
	"res://scenes/maps/TestMap.tscn",
	"res://scenes/maps/GlacierMaze.tscn",
	"res://scenes/maps/BlizzardHighlands.tscn",
	"res://scenes/maps/IceCave.tscn",
	"res://scenes/maps/SnowyPeak.tscn",
]
const BOSS_SCENES: Array[Dictionary] = [
	# Seconds from the first pose to the imprint, then to the end of recovery.
	{"path": "res://scenes/enemies/IceLynx.tscn", "marker": "NarrativeScratchMarks", "beats": Vector2(0.34, 0.64)},
	{"path": "res://scenes/enemies/FrozenGuard.tscn", "marker": "NarrativeGateSeal", "beats": Vector2(0.42, 0.76)},
	{"path": "res://scenes/enemies/AvalancheGiant.tscn", "marker": "NarrativeChains", "beats": Vector2(0.54, 0.88)},
	{"path": "res://scenes/enemies/SnowKing.tscn", "marker": "NarrativeCrownRift", "beats": Vector2(0.48, 0.90)},
]

var _failures: Array[String] = []
var _snapshot: Dictionary = {}


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-") or SaveSystem.has_save():
		get_tree().quit(2)
		return
	call_deferred("_run")


func _run() -> void:
	_take_snapshot()
	_reset_test_state()
	await _test_trail_records()
	await _test_boss_intro_actions()
	_test_ending_responses()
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


# Use the instantiated maps, not source files: a release pack contains compiled scenes.
func _test_trail_records() -> void:
	for act in MAP_SCENES.size():
		var region = load(MAP_SCENES[act]).instantiate()
		var id := StoryLogManager.MENTOR_ACTION_IDS[act]
		var copies := 0
		for item in region.find_children("*", "Area2D", true, false):
			if item.get("entry_id") == id and item.has_method("mark_read"):
				copies += 1
				item.mark_read(false)
		_expect(copies == 1 and StoryLogManager.is_read(id), "%s is readable in act %d" % [id, act + 1])
		_expect(GameManager.has_story_flag(StoryLogManager.MENTOR_ACTION_COMPLETE_FLAG) == (act == 4),
			"only the fifth act completes the mentor line")

		if act in [1, 2, 3]:
			var keeper := StoryLogManager.BOSS_IDENTITY_IDS[act - 1]
			region.call("_record_boss%d_identity" % act)
			_expect(StoryLogManager.is_read(keeper), "the arena records " + keeper)
			_expect(GameManager.has_story_flag(StoryLogManager.BOSS_IDENTITY_COMPLETE_FLAG) == (act == 3),
				"three different identities complete the line")
		elif act == 4:
			await _test_final_gate_contract(region)
		region.free()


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
			var start := Engine.get_physics_frames()
			var mark := -1
			boss.play_narrative_intro_pose()
			for frame in 120:
				if mark == -1 and boss.has_node(definition.marker):
					mark = Engine.get_physics_frames() - start
				if not boss._narrative_intro_active: break
				await get_tree().physics_frame
			# Physics-frame observers see the imprint on the tick after it was placed.
			var expected := Vector2i((definition.beats * Engine.physics_ticks_per_second).ceil()) + Vector2i.ONE
			var actual := Vector2i(mark, Engine.get_physics_frames() - start)
			var drift := (actual - expected).abs()
			_expect(maxi(drift.x, drift.y) <= 1, "%s imprint and recovery: %s vs %s" % [boss.name, actual, expected])
			_expect(not boss._narrative_intro_active, "%s settles before combat" % boss.name)
			_expect(frames.size() >= 8 and paint.flip_h and paint.frame == 0,
				"%s faces the entrance, moves through registered poses and settles" % boss.name)
			_expect(not boss.counter_open, "%s does not offer a counter for entering the room" % boss.name)
			var imprint := boss.get_node_or_null(String(definition.get("marker", ""))) as Node2D
			_expect(is_instance_valid(imprint), "%s creates its unique pre-fight visual" % boss.name)
			if is_instance_valid(imprint):
				var anchor := imprint.global_position
				var body := boss.get_node("CollisionShape2D") as CollisionShape2D
				var ground := body.to_global(Vector2.DOWN * body.shape.get_rect().end.y)
				var height := ground.y - anchor.y
				match definition.marker:
					"NarrativeCrownRift":
						_expect(height > 241 and height < 270, "the broken crown clears the visor")
					"NarrativeChains":
						_expect(height >= 9 and height <= 16, "the split links land on the ice")
				boss.position += Vector2(155,-75)
				await get_tree().process_frame
				_expect(imprint.global_position.is_equal_approx(anchor),"%s leaves the mark in the arena" % boss.name)
				await get_tree().create_timer(1.05).timeout
				_expect(not is_instance_valid(imprint),"%s clears its opening before combat" % boss.name)
		boss.queue_free()
		await get_tree().process_frame
		# Leave once during anticipation and once during recovery. The audit
		# runner rejects leaked tweens even when the scene otherwise succeeds.
		for delay in [0.05, 0.58]:
			var interrupted := scene.instantiate()
			add_child(interrupted)
			interrupted.set_physics_process(false)
			interrupted.play_narrative_intro_pose()
			await get_tree().create_timer(delay).timeout
			_expect(interrupted._narrative_intro_active, "leave %s mid-pose" % interrupted.name)
			interrupted.queue_free()
			await get_tree().process_frame


func _test_ending_responses() -> void:
	var village = load("res://scenes/maps/EndingVillage.tscn").instantiate()
	# Each recollection needs to agree with the person and the object beside them,
	# regardless of the order in which the skier finished the three collections.
	var replies := [
		["mentor_action_line_complete", "GuideNpc", "MentorLantern", "五张纸"],
		["three_lockkeeper_records_complete", "SmithNpc", "LockkeeperMemorial", "三块铜牌"],
		["hidden_cache_trail_complete", "ChildNpc", "TrailblazerBanner", "开路人旗"],
	]
	for mask in 8:
		for i in replies.size():
			GameManager.set_story_flag(replies[i][0], bool(mask & (1 << i)))
		village._refresh_collection_memorials()
		var page: String = village._build_intro_quote()
		for row in replies:
			var active := GameManager.has_story_flag(row[0])
			var npc = village.get_node(row[1])
			var expected: String = npc.response_dialogue if active else npc.dialogue_text
			_expect(npc.dialogue_text != npc.response_dialogue and npc.get_resolved_dialogue() == expected,
				"%s has the right response for %d" % [row[1], mask])
			_expect(village.get_node(row[2]).visible == active and (row[3] in page) == active,
				"%s matches the homecoming page for %d" % [row[2], mask])
	village.free()


func _test_final_gate_contract(peak) -> void:
	peak._record_final_boss_identity()
	var king := StoryLogManager.get_entry("snow_king_last_gate_identity")
	_expect("最后一扇门" in king.get("body", ""), "the King gives his own identity")
	peak._ensure_final_boss_arena_layout()
	var court = peak.get_node("GeneratedFinalBossArenaLayout")
	var entrance := court.get_node("FinalBossEntryGate/Col") as CollisionShape2D
	var exit := court.get_node("FinalBossExitGate/Col") as CollisionShape2D
	_expect(entrance.disabled and not exit.disabled, "the court admits the skier before the encounter")
	peak._lock_final_boss_arena()
	await get_tree().process_frame
	_expect(not entrance.disabled and not exit.disabled, "the final arena locks both escape directions")

	# HomecomingAudit actually presses this button and checks the village spawn.
	var screen = peak.get_node("HUD/VictoryOverlay")
	screen.owner = null
	screen.get_parent().remove_child(screen)
	add_child(screen)
	_expect(screen.get_node("Dawn").texture == preload("res://assets/generated/cg/final_boss_remnant_cg.png")
		and screen.get_node("VBox/EpilogueBtn").pressed.is_connected(screen._on_epilogue_pressed),
		"the victory scene shows the final painting and offers the epilogue")
	screen.free()


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)
