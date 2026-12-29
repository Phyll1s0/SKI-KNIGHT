extends "res://tests/SkiTraversalAudit.gd"

const Rack := preload("res://scripts/systems/AfterlightRack.gd")
const Reader := preload("res://scripts/ui/AfterlightAlbum.gd")
const Art := preload("res://scripts/patrol/AfterlightArt.gd")
const Plate := preload("res://scripts/systems/GlassPlate.gd")
const VILLAGE := preload("res://scenes/maps/EndingVillage.tscn")


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		push_error("AfterlightAlbumAudit requires an isolated QA profile")
		get_tree().quit(2)
		return
	TrailOptions.values.titles = false
	StoryLogManager.reset()
	_combinations()
	_pages()
	_half_pages()
	await _village(PackedInt32Array([0, 0, 0, 0, 0]))
	await _village(PackedInt32Array([1, 0, 0, 0, 0]))
	await _village(PackedInt32Array([0, 2, 0, 0, 0]))
	await _village(PackedInt32Array([1, 2, 3, 0, 1]))
	await _village(PackedInt32Array([3, 3, 3, 3, 3]))
	Input.action_release("brake")
	for failure in failures:
		push_error("AFTERLIGHT ALBUM: " + failure)
	if failures.is_empty():
		print("AFTERLIGHT_ALBUM_AUDIT_OK combinations=1024 pages=20 partial=20 villages=5")
	get_tree().quit(0 if failures.is_empty() else 1)


# Fixtures use only in-memory flags. In particular, they do not invoke
# rewards, journal collection handlers, or save any slot.
func _seed(states: PackedInt32Array) -> void:
	for i in Art.FLAGS.size():
		GameManager.story_flags[Art.FLAGS[i]] = bool(states[i] & 2)
		GameManager.story_flags[StoryLogManager.get_read_flag(Plate.TRAIL[i])] = bool(states[i] & 1)


func _combinations() -> void:
	var states := PackedInt32Array([0, 0, 0, 0, 0])
	for pattern in 1024:
		var all_film := true
		for i in states.size():
			states[i] = (pattern >> (2 * i)) & 3
			all_film = all_film and (states[i] & 1) != 0
		_seed(states)
		_expect(Reader.snapshot() == states, "flag mapping %d" % pattern)
		_expect(Plate.can_develop() == all_film, "original collection changed %d" % pattern)
	# The summary bit is redundant once both interactions are saved.
	for i in Art.FLAGS.size():
		var key: String = Art.FLAGS[i]
		for bits in 8:
			GameManager.story_flags[key] = bool(bits & 4)
			GameManager.story_flags[key + "_set"] = bool(bits & 1)
			GameManager.story_flags[key + "_found"] = bool(bits & 2)
			var prior := GameManager.story_flags.duplicate(true)
			var complete := bool(bits & 4) or ((bits & 3) == 3)
			_expect(Reader.snapshot()[i] == (1 + 2 * int(complete)), "incomplete record %s/%d" % [key, bits])
			_expect(GameManager.story_flags == prior, "reading repaired a flag on disk")
		GameManager.story_flags.erase(key + "_set")
		GameManager.story_flags.erase(key + "_found")
	# Real journal membership must work even without a legacy flag.
	states.fill(0)
	_seed(states)
	for i in Art.FLAGS.size():
		StoryLogManager.read_entries[Plate.TRAIL[i]] = {"id": Plate.TRAIL[i]}
		states[i] = 1
		_expect(Reader.snapshot() == states, "journal-only plate %d" % i)
		StoryLogManager.read_entries.erase(Plate.TRAIL[i])
		states[i] = 0


func _pages() -> void:
	var album := Reader.new()
	add_child(album)
	var states := PackedInt32Array([0, 0, 0, 0, 0])
	album.open(states)
	_expect(not album.visible and not get_tree().paused, "empty album opened")
	var captions := {}
	for i in states.size():
		for state in 4:
			states.fill(0)
			# A different page unlocks the album even when this one is blank.
			states[(i + 1) % states.size()] = 2
			states[i] = state
			album.open(states)
			album.select(i)
			_expect(album.visible and get_tree().paused, "missing modal")
			_expect((album.photo.texture != null) == bool(state & 1), "negative visibility %d:%d" % [i, state])
			_expect((album.gift.texture != null) == bool(state & 2), "object visibility %d:%d" % [i, state])
			if state & 1:
				_expect(album.photo.texture == Plate.view_for(Plate.TRAIL[i]), "wrong negative %d" % i)
			if state & 2:
				var gift := album.gift.texture as AtlasTexture
				_expect(gift != null and gift.region == Art.CUTS[i] and gift.atlas == Art.SHEET, "object cut %d" % i)
			var text := album.words.text
			_expect(not text.is_empty() and not captions.has(text), "missing or repeated note " + text)
			captions[text] = true
			_expect(album.words.get_line_count() <= 3, "overlong note " + text)
			_expect(album._negative_site.text.ends_with(Reader.PLACES[i]), "wrong photo location")
			_expect(album._item_site.text.ends_with(Art.ROOMS[i]), "wrong object location")
			album.close()
			_expect(not get_tree().paused, "pause leak after leaf %d" % i)
	_expect(captions.size() == 20, "expected twenty notes")
	album.free()


# Reload after leaving either end of each switchback. A neighbouring
# photograph opens the rack even when this room's camera is still full.
func _half_pages() -> void:
	const FIND := ["回邮戳", "解结", "短风带", "托盘", "尖脊"]
	const WORK := ["印泥", "绳盘", "轮子", "铜模", "镜架"]
	var blank := SaveSystem.capture_progress().duplicate(true)
	var album := Reader.new()
	add_child(album)
	for first: String in ["_set", "_found"]:
		for parity in 2:
			SaveSystem.apply_progress(blank, true)
			var states := PackedInt32Array()
			for i in Art.FLAGS.size():
				GameManager.set_story_flag(Art.FLAGS[i] + first)
				states.append(int(i % 2 == parity))
				if states[i]:
					StoryLogManager.record_entry(Plate.TRAIL[i], "旧底片", "还没晒干。", Reader.PLACES[i], "底片", false)
			_expect(SaveSystem.save(), "save one impression per room")
			SaveSystem.apply_progress(blank, true)
			SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
			var prior := GameManager.story_flags.duplicate(true)
			var log_before := StoryLogManager.serialize()
			var checksum := FileAccess.get_sha256(SaveSystem.SAVE_PATH)
			_expect(Reader.snapshot() == states, "partial trip must not issue a keepsake")
			album.open(Reader.snapshot())
			for i in Art.FLAGS.size():
				var target: String = FIND[i] if first == "_set" else WORK[i]
				album.select(i)
				_expect(target in album.words.text and album._item_site.text == "回到" + Art.ROOMS[i]
					and album._item_title.text == "夹签上的字",
					"missing return cue " + Art.FLAGS[i] + first + " / " + album.words.text)
				_expect(album.gift.texture == null and album.words.get_line_count() <= 3
					and (album.photo.texture != null) == bool(states[i]) and "0 / 5" in album._margin.text,
					"unfinished page leaked a reward or overflowed " + Art.FLAGS[i])
			album.close()
			_expect(GameManager.story_flags == prior and StoryLogManager.serialize() == log_before
				and FileAccess.get_sha256(SaveSystem.SAVE_PATH) == checksum, "return cue wrote progress")
			# Both halves without a summary are already complete on older slots.
			for flag: String in Art.FLAGS:
				GameManager.set_story_flag(flag + ("_found" if first == "_set" else "_set"))
			album.open(Reader.snapshot())
			for i in Art.FLAGS.size():
				album.select(i)
				_expect(album.gift.texture != null and album.words.text == Reader.NOTES[i][states[i] + 2],
					"stale half-page after finishing " + Art.FLAGS[i])
			album.close()
	album.free()
	SaveSystem.apply_progress(blank, true)


func _village(states: PackedInt32Array) -> void:
	_seed(states)
	GameManager.story_flags["village_departure"] = true
	var map := VILLAGE.instantiate()
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	var rack := map.get_node("AfterlightRack") as Rack
	var rider := map.get_node("Player") as CharacterBody2D
	if rack == null:
		_expect(false, "no rack")
		_depart(map)
		return
	_expect(rack.slots == states, "wrong village state " + str(states))
	_expect(rack.has_node("Camera") == (states.count(3) == 5), "completion camera")
	for i in states.size():
		_expect(rack.has_node(Plate.TRAIL[i]) == bool(states[i] & 1), "missing or leaked print %d" % i)
		_expect(rack.has_node(Art.FLAGS[i]) == bool(states[i] & 2), "missing or leaked item %d" % i)
	Input.action_press("brake")
	rider.global_position = rack.global_position + Vector2.UP * 56
	rider.velocity = Vector2.ZERO
	await _frames(43)
	if states.count(0) == 5:
		_expect(not rack.visible and not rack.can_focus() and InteractionFocus.focused != rack, "blank rack took focus")
		_depart(map)
		return
	_expect(rack.can_focus() and InteractionFocus.focused == rack, "no rack focus " + str(rider.global_position))
	_expect(not map.get_node("ParcelSled").can_focus() and not map.get_node("SurveyStall").can_focus(), "shared village cue")
	var before := GameManager.story_flags.duplicate(true)
	var log_before := StoryLogManager.serialize()
	_press_interact()
	await _frames(2)
	if not rack.has_open_panel():
		_expect(false, "interaction did not open album")
		_depart(map)
		return
	var album := rack.album
	_expect(get_tree().paused and InteractionFocus.has_open_panel(), "modal lost focus")
	var first := states.find(3)
	if first < 0:
		first = states.find(2)
	if first < 0:
		first = states.find(1)
	_expect(album.index == first, "wrong initial page " + str(states))
	album.select(0)
	_key(KEY_LEFT)
	_expect(album.index == 4, "left did not wrap")
	_pad(JOY_BUTTON_RIGHT_SHOULDER)
	_expect(album.index == 0, "shoulder did not wrap")
	album._tabs[2].pressed.emit()
	_expect(album.index == 2, "tab did not select")
	_key(KEY_ESCAPE)
	await _frames(2)
	_expect(not get_tree().paused and not InteractionFocus.has_open_panel(), "Escape opened pause menu")
	_press_interact()
	_expect(rack.has_open_panel() and album.index == 2, "lost page on re-open")
	_pad(JOY_BUTTON_B)
	_expect(not get_tree().paused and not rack.has_open_panel(), "pad close")
	_press_interact()
	_expect(rack.has_open_panel(), "second re-open")
	_press_interact()
	_expect(not get_tree().paused and not rack.has_open_panel(), "interact close")
	if states.count(3) == 5:
		await _swapped_back(rack, rider)
	_expect(GameManager.story_flags == before and StoryLogManager.serialize() == log_before, "reading wrote progress")
	_press_interact()
	_expect(get_tree().paused, "test needs an open panel on departure")
	_depart(map)
	_expect(not get_tree().paused and not InteractionFocus.has_open_panel(), "stale panel after departure")


func _pad_event(button: int, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _swapped_back(rack: Rack, rider) -> void:
	# Gameplay polls Input independently of Viewport input handling.
	# Cover a held B after moving interact to the jump, attack or skill key.
	for button in [JOY_BUTTON_A, JOY_BUTTON_X, JOY_BUTTON_Y]:
		var swap := InputEventJoypadButton.new()
		swap.button_index = button
		KeybindManager.set_primary_event("interact", swap)
		Input.action_press("brake")
		await _frames(8)
		_pad_event(button, true)
		await _frames(2)
		_pad_event(button, false)
		_expect(rack.has_open_panel(), "swapped pad did not open %d" % button)
		_pad_event(JOY_BUTTON_B, true)
		await _frames(3)
		_pad_event(JOY_BUTTON_B, false)
		await _frames(3)
		_expect(not rack.has_open_panel() and not get_tree().paused, "B did not close %d" % button)
		_expect(rider.is_on_floor() and rider._jump_buffer_timer == 0.0 and rider._attack_timer == 0.0
				and rider._attack_buffer_timer == 0.0 and rider._skill_timer == 0.0, "B escaped to gameplay %d" % button)
		KeybindManager.reset_to_default()
		Input.action_press("brake")
		await _frames(55)


func _depart(map: Node) -> void:
	get_tree().current_scene = self
	map.free()
	Input.action_release("brake")
	_expect(not get_tree().paused, "village removal left the tree paused")
	if get_tree().paused:
		get_tree().paused = false


func _pad(button: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		get_viewport().push_input(event)


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		get_viewport().push_input(event)
