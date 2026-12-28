extends Node

const Book := preload("res://scripts/systems/BellChronicle.gd")
const Ribbon := preload("res://scripts/ui/PlateRibbon.gd")
const Reader := preload("res://scenes/ui/StoryLog.tscn")
const ITEMS := ["post", "ice", "wind", "forge", "lune"]
const DESTINATIONS := ["暖灰暗仓", "灯芯井", "叠帆间", "封炉配重窖", "失焦镜室"]
const OBJECTS := ["回邮戳", "红绳结", "小风带", "杯底", "背带扣"]
const TOOLS := ["印泥", "绳盘", "风轮", "铜模", "镜架"]
var failures: Array[String] = []
var reader: StoryLog
var slip: Ribbon
var notes := {}


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-") or SaveSystem.has_save():
		get_tree().quit(2)
		return
	process_mode = PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok and message not in failures:
		failures.append(message)


func _tap(event: InputEvent) -> void:
	for down in [true, false]:
		event.pressed = down
		get_viewport().push_input(event.duplicate(), true)


func _key(code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	_tap(key)


func _click(target: Control) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = target.get_global_rect().get_center()
	_tap(click)


func _layout() -> void:
	var index := reader._index
	var area := slip.get_global_rect()
	_check(index.get_global_rect().encloses(area), "slip inside index")
	for control in index._marks + [index._thread, index._story, index._chapter_only, index._snow]:
		if control.visible:
			_check(not area.intersects(control.get_global_rect()), "slip clear of index marks, stitches and controls")
	var caption := slip._caption
	var px := caption.get_theme_font_size("font_size")
	var width := caption.get_theme_font("font").get_string_size(caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	_check(area.encloses(caption.get_global_rect()) and width <= 303 and caption.get_line_count() == 1,
		"slip fits: " + caption.text)


func _seed() -> void:
	# An old book with single-paragraph negatives and no new object flags.
	var entries := {}
	for volume in Book.VOLUMES:
		for id: String in volume.slots:
			entries[id] = {"id": id, "title": "旧信", "body": "纸的背面有我的签名。",
				"type": "底片" if id.begins_with("plate_") or id == "home_negatives" else "纸条"}
	StoryLogManager.deserialize({"entries": entries, "order": entries.keys(),
		"bookmark": "plate_lune", "unread": {"rail_letter": "page", "lamp_glove": "page"}})
	_check(StoryLogManager.get_read_count() == 72, "72 pages in the old book")


func _states() -> void:
	for i in ITEMS.size():
		var page: String = "plate_" + ITEMS[i]
		var base: String = "afterlight_" + ITEMS[i]
		reader._by_id(page)
		_check(slip.visible and not slip.unfolded, "folded on opening " + page)
		var original := StoryLogManager.serialize()
		for flags in [0, 1, 2, 7, 4, 3, 5, 6]:
			GameManager.set_story_flag(base + "_set", bool(flags & 1))
			GameManager.set_story_flag(base + "_found", bool(flags & 2))
			GameManager.set_story_flag(base, bool(flags & 4))
			var before := GameManager.story_flags.duplicate()
			_click(slip)
			var words := slip._caption.text
			_check(slip.unfolded, "one click reveals the slip")
			if flags in [0, 1, 2, 7]:
				notes[words] = true
			if flags == 0:
				_check(DESTINATIONS[i] in words and "村口" not in words, "old negative " + page)
			elif flags == 1:
				_check(DESTINATIONS[i] in words and OBJECTS[i] in words, "tool first " + page)
			elif flags == 2:
				_check(DESTINATIONS[i] in words and TOOLS[i] in words, "found first " + page)
			else:
				_check("翻相纸" in words and OBJECTS[i] in words, "paired " + page)
				_check(notes.has(words), "legacy pairing uses the same note " + page)
			_layout()
			reader._index.toggle_index()
			_layout()
			reader._index.toggle_index()
			_click(slip)
			_check(not slip.unfolded and "回访夹签" in slip._caption.text, "refold")
			_check(original == StoryLogManager.serialize() and before == GameManager.story_flags,
				"no new page, flag, unread seal or bookmark movement")
		GameManager.set_story_flag(base + "_set")
		GameManager.set_story_flag(base + "_found")
		GameManager.set_story_flag(base, false)
	_check(notes.size() == 20, "twenty distinct notes")


func _pad(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	_tap(event)


func _rebound() -> void:
	reader._by_id("plate_post")
	var before := StoryLogManager.serialize()
	KeybindManager.set_primary_key("brake", KEY_INSERT)
	_key(KEY_S)
	_check(not slip.unfolded and slip._caption.text.ends_with(KeybindManager.get_prompt_text("brake")),
		"old key released, new prompt followed")
	_key(KEY_INSERT)
	_check(slip.unfolded, "rebound keyboard brake")
	_key(KEY_INSERT)
	KeybindManager.set_primary_key("brake", KEY_PAGEDOWN)
	_check(slip._caption.text.ends_with(KeybindManager.get_prompt_text("field_kit")), "page key borrows field kit")
	_key(KEY_I)
	_check(slip.unfolded, "keyboard fallback opens slip")
	_key(KEY_I)
	_check(not slip.unfolded and before == StoryLogManager.serialize(), "remap leaves the page alone")
	_key(KEY_PAGEDOWN)
	_check(reader._choice != "plate_post" and not slip.visible, "PageDown still turns")
	KeybindManager.restore_action("brake")

	for button in [JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_A]:
		reader._by_id("plate_post")
		var binding := InputEventJoypadButton.new()
		binding.button_index = button
		KeybindManager.set_primary_event("brake", binding)
		_pad(JOY_BUTTON_GUIDE)
		_check(slip._caption.text.ends_with(KeybindManager.get_prompt_text("toggle_minimap")), "pad fallback prompt")
		_layout()
		_pad(JOY_BUTTON_RIGHT_STICK)
		_check(slip.unfolded, "pad fallback opens slip")
		_pad(JOY_BUTTON_RIGHT_STICK)
		_pad(button)
		_check(not slip.unfolded and (reader._choice != "plate_post" or reader._spread.visible),
			"pad navigation and accept stay with the book")
		if reader._spread.visible:
			reader._return_to_notes()
		KeybindManager.restore_action("brake")

	for order in [[JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER],
			[JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_LEFT_SHOULDER]]:
		reader._by_id("plate_post")
		var brake := InputEventJoypadButton.new()
		brake.button_index = order[0]
		var glance := InputEventJoypadButton.new()
		glance.button_index = order[1]
		KeybindManager.set_primary_event("brake", brake)
		KeybindManager.set_primary_event("toggle_minimap", glance)
		_pad(JOY_BUTTON_GUIDE)
		var spare := JOY_BUTTON_LEFT_STICK if order[0] == JOY_BUTTON_LEFT_SHOULDER else JOY_BUTTON_RIGHT_STICK
		_check(not slip.unfolded and slip._caption.text.ends_with(KeybindManager.get_prompt_text("minimap_zoom_in")),
			"both shoulders reserved, show the displaced stick")
		_layout()
		_pad(spare)
		_check(slip.unfolded and reader._choice == "plate_post", "displaced stick opens the slip")
		_pad(spare)
		_check(not slip.unfolded and before == StoryLogManager.serialize(), "displaced stick closes without edits")
		_pad(JOY_BUTTON_RIGHT_SHOULDER)
		_check(reader._choice != "plate_post" and not slip.visible, "both shoulders still turn pages")
		KeybindManager.restore_action("toggle_minimap")
		KeybindManager.restore_action("brake")

	reader._by_id("plate_post")
	var trigger := InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_RIGHT
	for value in [0.0, 0.8, 1.0, 0.55, 0.9, 0.0]:
		trigger.axis_value = value
		get_viewport().push_input(trigger.duplicate(), true)
	_check(slip.unfolded, "holding the trigger unfolds once")
	_pad(JOY_BUTTON_LEFT_STICK)
	_check(not slip.unfolded, "default restored after gamepad changes")


func _controls() -> void:
	var previous: bool = TrailOptions.values.input_hints
	TrailOptions.values.input_hints = true
	reader._by_id("plate_post")
	var before := StoryLogManager.serialize()
	_key(KEY_S)
	_check(slip.unfolded, "keyboard opens the slip")
	_pad(JOY_BUTTON_LEFT_STICK)
	_check(not slip.unfolded and KeybindManager.get_prompt_text("brake") in slip._caption.text, "pad folds and relabels")
	_layout()
	_pad(JOY_BUTTON_LEFT_STICK)
	_check(slip.unfolded, "pad opens the slip")
	_click(slip)
	_check(not slip.unfolded and before == StoryLogManager.serialize(), "device change leaves the book alone")
	reader._browse(1)
	_check(not slip.visible, "previewing another volume hides the slip")
	reader._browse(0)
	_check(slip.visible and not slip.unfolded, "return to a closed slip")
	_rebound()
	TrailOptions.values.input_hints = false
	reader._by_id("plate_post")
	_check(slip._caption.text == "回访夹签", "respect disabled input hints")
	_key(KEY_S)
	_check(slip.unfolded, "hidden hints leave input available")
	_key(KEY_S)
	TrailOptions.values.input_hints = previous
	_key(KEY_RIGHT)
	_check(reader._choice != "plate_post" and not slip.visible, "field shortcuts do not steal page turns")


func _run() -> void:
	_check(Ribbon.note("plate_post").is_empty(), "unseen plate")
	_seed()
	reader = Reader.instantiate()
	add_child(reader)
	reader.open_log()
	slip = reader._index._ribbon
	await get_tree().process_frame
	_check(reader._choice == "plate_lune" and "64" in reader._number.text, "old ribbon still opens page 64")
	_states()
	_controls()
	GameManager.set_story_flag("aurora_homecoming")
	reader._by_id("plate_lune")
	_check("最后一格" in reader._detail_body.text, "photograph still pending")
	GameManager.set_story_flag("ending_aurora")
	reader._by_id("plate_lune")
	_check("第六张" in reader._detail_body.text, "last plate keeps its own marginal note")
	reader._by_id("home_negatives")
	_check(not slip.visible and Ribbon.note("home_negatives").is_empty() and "72" in reader._number.text, "sixth negative untouched")
	reader.close_log()
	StoryLogManager.bookmark = "plate_ice"
	SaveSystem.save()
	var disk := SaveSystem._read_slot()
	StoryLogManager.deserialize(disk.story_log)
	reader.open_log()
	_check(reader._choice == "plate_ice" and StoryLogManager.get_read_count() == 72, "disk round trip")
	_click(slip)
	_check("红绳结" in slip._caption.text, "paired note after restore")
	reader.close_log()
	_check(SaveSystem._read_slot() == disk, "folding alone makes no save changes")
	StoryLogManager.reset()
	GameManager.story_flags.clear()
	reader.open_log()
	_check(not slip.visible and slip._caption.text.is_empty(), "no previous profile on empty pages")
	reader.close_log()
	if failures.is_empty():
		print("PLATE_RIBBON_AUDIT_OK notes=", notes.size(), " pages=72 states=40")
	else:
		for issue in failures:
			push_error(issue)
	get_tree().quit(int(not failures.is_empty()))
