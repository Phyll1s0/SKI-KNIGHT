extends Node

const Voices := preload("res://scripts/systems/VillageEchoes.gd")
const Village := preload("res://scenes/maps/EndingVillage.tscn")
const Fate := preload("res://scripts/systems/SummitFate.gd")
const KEYS := ["post", "ice", "wind", "forge", "lune"]
const ACTORS := ["PostFriend", "PostFriend", "ChildNpc", "ForgeFriend", "ForgeFriend"]
const NEIGHBOURS := ["post_ice", "ice_wind", "wind_forge", "forge_lune", "lune_post"]
const PAIRS := ["PostFriend", "ChildNpc", "ChildNpc", "ForgeFriend", "PostFriend"]
const BLOCKS := [Fate.RIFT, Fate.CLEAR, Fate.NIGHT, Fate.PRINT]
var failures: Array[String] = []
var coverage := {}
var scenes := 0


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-") or SaveSystem.has_save():
		get_tree().quit(2)
		return
	process_mode = PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok and message not in failures:
		failures.append(message)


func _matrix() -> void:
	# These are deliberately constructed states, including out-of-order items.
	GameManager.story_flags = {Fate.HOME: true, Voices.INTRO: true}
	for objects in 32:
		for i in KEYS.size():
			var flag: String = "afterlight_" + KEYS[i]
			GameManager.story_flags[flag] = bool(objects & (1 << i))
			GameManager.story_flags[flag + "_found"] = false
			GameManager.story_flags[flag + "_set"] = false
		for film in 32:
			for i in KEYS.size():
				GameManager.story_flags[StoryLogManager.get_read_flag("plate_" + KEYS[i])] = bool(film & (1 << i))
			var before := GameManager.story_flags.duplicate()
			var voices := Voices.replies()
			_check(GameManager.story_flags == before, "lookup must leave the player's slot alone")
			_check(voices.has("PostFriend") == bool(objects & 3), "post or ice belongs to the courier")
			_check(voices.has("ChildNpc") == bool(objects & 4), "only the wind band belongs to the child")
			_check(voices.has("ForgeFriend") == bool(objects & 24), "cup or strap belongs to the apprentice")
			for actor in voices:
				var reply: String = voices[actor]
				_check(actor in ACTORS and Voices.LINES.has(reply), "no substitution for elder, smith or mentor")
				for item in reply.split("_"):
					if item != "print":
						_check(item in KEYS and bool(objects & (1 << KEYS.find(item))), "no unseen object in " + reply)
				coverage[reply] = true
			for i in KEYS.size():
				if objects == 1 << i:
					var suffix := "_print" if film & objects else ""
					_check(voices.get(ACTORS[i]) == KEYS[i] + suffix, "single item with or without its own plate")
				if objects == ((1 << i) | (1 << ((i + 1) % KEYS.size()))):
					_check(voices.get(PAIRS[i]) == NEIGHBOURS[i], "pair " + NEIGHBOURS[i])
			for i in KEYS.size():
				var key: String = "afterlight_" + KEYS[i]
				var paired := bool(objects & (1 << i))
				GameManager.story_flags[key] = false
				GameManager.story_flags[key + "_set"] = paired or i % 2 == 0
				GameManager.story_flags[key + "_found"] = paired or i % 2 == 1
			var interrupted := GameManager.story_flags.duplicate()
			_check(Voices.replies() == voices, "both ends count, a single end stays silent")
			_check(GameManager.story_flags == interrupted, "no write to repair a missing summary")
			GameManager.story_flags = before.duplicate()
			for block in BLOCKS + [Fate.HOME, Voices.INTRO]:
				GameManager.story_flags[block] = block in BLOCKS
				_check(Voices.replies().is_empty(), "priority " + block)
				GameManager.story_flags = before.duplicate()
	_check(coverage.size() == Voices.LINES.size() and coverage.size() == 15, "all fifteen lines are reachable")


func _collect(village: Node) -> Dictionary:
	var result := {}
	for name_id in ["GuideNpc", "SmithNpc", "ChildNpc", "ForgeFriend", "PostFriend"]:
		var npc = village.get_node_or_null(name_id)
		if npc:
			result[name_id] = [npc.display_name, npc.response_flag, npc.dialogue_text, npc.response_dialogue]
	return result


func _turns(village: Node, expected: Dictionary) -> void:
	var talk = village.get_node("HUD").dialogue
	for actor: String in expected:
		var npc = village.get_node(actor)
		for alternate in [false, true]:
			GameManager.set_story_flag(npc.response_flag, alternate)
			var lines: PackedStringArray = npc.get_resolved_dialogue().split("\n", false)
			for sentence in lines:
				npc.use_focused()
				_check(talk.actor == npc and talk.line.text == sentence, "original speech before the slip " + actor)
				_check(talk.line.get_line_count() <= 2, "two-line speech bubble " + actor)
			_check(lines[-1] == Voices.LINES[expected[actor]], "last extra turn " + actor)
			npc.use_focused()
			_check(talk._leaving, "one more interaction closes the dialogue " + actor)


func _visit(stage: String, mount: bool) -> Dictionary:
	StoryLogManager.reset()
	GameManager.story_flags.clear()
	for key in KEYS:
		if stage == "lamps":
			GameManager.set_story_flag("afterlight_" + key + "_set")
			GameManager.set_story_flag("afterlight_" + key + "_found")
		else:
			GameManager.set_story_flag("afterlight_" + key)
	if stage != "morning":
		GameManager.set_story_flag(Fate.HOME)
	if stage not in ["morning", "first"]:
		GameManager.set_story_flag(Voices.INTRO)
	if stage == "night" or stage == "photo":
		GameManager.set_story_flag(Fate.NIGHT)
	if stage == "photo":
		GameManager.set_story_flag(Fate.PRINT)
	if stage == "lamps":
		GameManager.set_story_flag(Fate.LIGHTS)
		GameManager.set_story_flag("mentor_action_line_complete")
		GameManager.set_story_flag("hidden_cache_trail_complete")
		GameManager.set_story_flag("three_lockkeeper_records_complete")
		GameManager.set_story_flag("gallery_friends_rang")
	var expected := Voices.replies()
	var village := Village.instantiate()
	village.area_title = ""
	var echo := village.get_node_or_null("VillageEchoes")
	_check(echo != null and echo.get_script() == Voices, "attach the scene node in the test build")
	if not mount and echo:
		echo.free()
	get_tree().root.add_child(village)
	get_tree().current_scene = village
	for i in 6:
		await get_tree().process_frame
	if stage == "first":
		_check(GameManager.has_story_flag(Voices.INTRO), "first visit let the original deferred intro finish")
	var result := _collect(village)
	if mount:
		var extra := Voices.new()
		village.add_child(extra)
		_check(_collect(village) == result, "repeat mount preserves the visit, including first-arrival silence")
		if not expected.is_empty():
			_turns(village, expected)
	get_tree().current_scene = self
	village.queue_free()
	await get_tree().process_frame
	scenes += 1
	return result


func _run() -> void:
	_matrix()
	for stage in ["morning", "first", "dawn", "lamps", "night", "photo"]:
		var original := await _visit(stage, false)
		var actual := await _visit(stage, true)
		if stage in ["dawn", "lamps"]:
			for actor in ["ChildNpc", "ForgeFriend", "PostFriend"]:
				var key: String = {"ChildNpc":"ice_wind", "ForgeFriend":"forge_lune", "PostFriend":"lune_post"}[actor]
				var words: String = Voices.LINES[key]
				for column in [2, 3]:
					original[actor][column] += "\n" + words
		_check(original == actual, "exact original or one extra line in " + stage)
	if failures.is_empty():
		print("VILLAGE_ECHOES_AUDIT_OK combinations=1024 interrupted=1024 priority=6144 lines=", coverage.size(), " scenes=", scenes)
	else:
		for issue in failures:
			push_error(issue)
	get_tree().quit(int(not failures.is_empty()))
