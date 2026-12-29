extends Node

const Story := preload("res://scripts/systems/BellChronicle.gd")
const Notes := preload("res://scripts/systems/SnowNotes.gd")
const Reader := preload("res://scenes/ui/StoryLog.tscn")
const Index := preload("res://scripts/ui/ChronicleIndex.gd")
const PLATES := ["powder", "track", "ice", "thin_ice", "wind", "scree", "slush", "cornice"]
const SITES := {
	"thin_ice": "冻浦码头", "track": "雪道涵洞", "powder": "旧试板坪", "ice": "靴印岬",
	"wind": "旧压石场", "slush": "融金槽", "cornice": "蓝旗阵", "scree": "旧压石场",
}
var _notes := StoryLogManager.snow_notes
var _reader: StoryLog
var _failures: Array[String] = []
var _receipts: Array[String] = []


func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-") or SaveSystem.has_save():
		get_tree().quit(2)
		return
	process_mode = PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		_failures.append(reason)


func _run() -> void:
	StoryLogManager.imprint.connect(func(id, _kind): _receipts.append(id))
	_check_encounters()
	_check_slots()
	SaveSystem.select_slot(3)
	_reader = Reader.instantiate()
	add_child(_reader)
	await _check_empty_book()
	await _check_spreads()
	await _check_bookmark()
	_check_directory()
	_reader.free()
	if _failures.is_empty():
		print("SNOW_NOTES_AUDIT_OK")
	for reason in _failures:
		push_error(reason)
	get_tree().quit(int(not _failures.is_empty()))


func _check_encounters() -> void:
	var flags := GameManager.story_flags.duplicate(true)
	var book := StoryLogManager.serialize()
	book.erase("snow_notes")
	_check(not StoryLogManager.record_terrain("snow", "雪道")
		and not StoryLogManager.record_terrain("ice", " ")
		and not StoryLogManager.record_terrain("track", "雪道", "slope_turn")
		and not StoryLogManager.record_terrain("wind", "山口", "crossed")
		and _notes.pages.is_empty(), "invalid observations and turns alone cannot discover a page")
	for kind in SITES:
		_check(StoryLogManager.record_terrain(kind, SITES[kind]), "discover " + kind)
		_check(not StoryLogManager.record_terrain(kind, "第二处"), "keep the first location " + kind)
		_check(_notes.postscripts(kind).is_empty(), "no promised outcomes " + kind)
		for event in Notes.LEAVES[kind].after:
			_check(StoryLogManager.record_terrain(kind, "第二处", event)
				and not StoryLogManager.record_terrain(kind, "第三处", event), "one postscript " + event)
		_check(_notes.pages[kind].site == SITES[kind] and _notes.postscripts(kind).size() in [1, 2],
			"keep the opening and at most two postscripts " + kind)
	_check(StoryLogManager.record_terrain("track", "新坡", "slope_turn")
		and not StoryLogManager.record_terrain("powder", "新坡", "slope_turn"), "one turn in the whole book")
	_check(not StoryLogManager.record_terrain("powder", "雪窝", "landed")
		and not StoryLogManager.record_terrain("ice", "冰川", "missed_stop")
		and "卷了起来" in _notes.opening("powder") and "围巾" in _notes.opening("ice"),
		"later falls and failed brakes cannot rewrite a neutral opening")
	_check(_notes.postscripts("ice") == [Notes.LEAVES.ice.after.carve_stop, Notes.LEAVES.ice.after.carve_turn],
		"show the contrasting experiences without forgetting the earlier stop")
	var after := StoryLogManager.serialize()
	after.erase("snow_notes")
	_check(after == book and GameManager.story_flags == flags and _receipts.is_empty()
		and not Story.complete() and not SaveSystem.has_save(), "no story, HUD, completion or save side effects")
	var stored := StoryLogManager.serialize()
	StoryLogManager.reset()
	_check(_notes.pages.is_empty(), "new journeys do not inherit snow")
	StoryLogManager.deserialize(JSON.parse_string(JSON.stringify(stored)))
	_check(_notes.pages.keys() == SITES.keys() and _notes.serialize() == stored.snow_notes,
		"JSON preserves encounter order, observations and locations")
	StoryLogManager.deserialize(book)
	_check(_notes.pages.is_empty(), "an old book opens without inferred terrain")
	StoryLogManager.record_terrain("powder", "雪窝", "landed")
	StoryLogManager.record_terrain("ice", "冰川", "missed_stop")
	var snapshot := StoryLogManager.serialize()
	StoryLogManager.record_terrain("ice", "冰川", "parallel_stop")
	StoryLogManager.deserialize(snapshot)
	_check("膝盖" in _notes.opening("powder") and "早停了腿" in _notes.opening("ice")
		and _notes.postscripts("ice").is_empty(), "the first landing and skid survive an isolated snapshot")
	StoryLogManager.record_terrain("thin_ice", "侧碛长台", "bridge")
	StoryLogManager.record_terrain("thin_ice", "冻浦码头", "crossed")
	StoryLogManager.deserialize(JSON.parse_string(JSON.stringify(StoryLogManager.serialize())))
	_check(_notes.pages.thin_ice.site == "侧碛长台" and _notes.pages.thin_ice.first == "bridge"
		and "气泡" not in _notes.opening("thin_ice") and "气泡" not in _notes.postscripts("thin_ice")[0],
		"an ice bridge over a ravine has no underwater bubbles, even after a lake crossing")
	StoryLogManager.deserialize({"snow_notes": {"bookmark": "wind", "pages": [
		null, 42, {}, {"kind": "unknown", "site": "空"}, {"kind": "scree", "site": false},
		{"kind": "wind", "site": "   "}, {"kind": "thin_ice", "site": "旧渡口", "first": 12,
			"events": [null, "carve_stop", "crossed", "crossed"]},
		{"kind": "thin_ice", "site": "第二处"}, {"kind": "ice", "site": "蓝湖", "events": "parallel_stop"},
	]}})
	_check(_notes.pages.keys() == ["thin_ice", "ice"] and _notes.bookmark.is_empty()
		and _notes.pages.thin_ice.site == "旧渡口" and _notes.pages.thin_ice.events == ["crossed"]
		and _notes.pages.ice.events.is_empty(), "skip damaged rows and unrelated, duplicate or malformed events")
	StoryLogManager.reset()


func _check_slots() -> void:
	SaveSystem.select_slot(1)
	StoryLogManager.record_terrain("ice", "靴印岬", "parallel_stop")
	_notes.bookmark = "ice"
	_check(SaveSystem.save(), "safe save without letters")
	StoryLogManager.reset()
	SaveSystem.select_slot(2)
	StoryLogManager.record_entry("old_letter", "旧信", "雪停了。", "村口", "纸条", false)
	StoryLogManager.record_terrain("wind", "风口")
	StoryLogManager.record_terrain("powder", "坡底")
	_notes.bookmark = "wind"
	_check(SaveSystem.save(), "second journey")
	var safe := SaveSystem._read_slot()
	GameManager.gold += 5
	_notes.bookmark = "powder"
	StoryLogManager.record_terrain("powder", "坡底", "soft_stop")
	SaveSystem.save_bookmark()
	safe.story_log.snow_notes.bookmark = "powder"
	_check(SaveSystem._read_slot() == safe, "a ribbon can move but cannot bank gold or an unsaved postscript")
	StoryLogManager.record_terrain("slush", "融金槽")
	_notes.bookmark = "slush"
	SaveSystem.save_bookmark()
	_check(SaveSystem._read_slot() == safe, "a partial save cannot point to an unsaved leaf")
	SaveSystem.select_slot(1)
	SaveSystem.apply_progress(SaveSystem._read_slot(), true)
	_check(_notes.pages.keys() == ["ice"] and _notes.bookmark == "ice"
		and _notes.pages.ice.events == ["parallel_stop"] and StoryLogManager.get_read_count() == 0,
		"first contact can also be a successful stop in a letterless slot")
	SaveSystem.select_slot(2)
	SaveSystem.apply_progress(SaveSystem._read_slot(), true)
	_check(_notes.pages.keys() == ["wind", "powder"] and _notes.bookmark == "powder"
		and StoryLogManager.bookmark == "old_letter", "independent letter and snow bookmarks after a slot change")
	StoryLogManager.reset()


func _press(event: InputEvent) -> void:
	for down in [true, false]:
		var input = event.duplicate()
		input.pressed = down
		get_viewport().push_input(input, true)


func _pad(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	_press(event)


func _key(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	_press(event)


func _click(button: Button) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = button.get_global_rect().get_center()
	InputMap.action_add_event("attack", event)
	_press(event)
	InputMap.action_erase_event("attack", event)


func _settle() -> void:
	await get_tree().create_timer(0.32).timeout
	await get_tree().process_frame


func _check_empty_book() -> void:
	_reader.open_log()
	var index := _reader._index
	var snow := _reader._snow
	_check(index._tabs.size() == 7 and not index._tabs[Index.PERSONAL].visible
		and not index._snow.visible and not snow.visible, "no trail tab before discovery")
	_reader.close_log()
	StoryLogManager.record_terrain("thin_ice", SITES.thin_ice)
	_reader.open_log()
	await _settle()
	_check(snow.visible and not index.visible and not _reader._entry.visible and get_tree().paused
		and not _reader._keys.visible and _reader.get_visible_entry_ids().is_empty(), "open without a letter")
	_check(snow._kind == "thin_ice" and not snow._previous.visible and not snow._next.visible
		and not snow._notes[0].visible and not snow._notes[1].visible, "no slots or pending experiences")
	_pad(JOY_BUTTON_DPAD_RIGHT)
	_check(snow._kind == "thin_ice", "stop at the last discovery")
	_pad(JOY_BUTTON_B)
	_check(index._snow.is_visible_in_tree() and not index._count.visible and not index._mode.visible
		and index._slots.is_empty() and not index._jump.visible, "an unnumbered insert, not an empty chapter")
	_click(index._snow)
	await _settle()
	_check(snow.visible, "a remapped left click still opens the mountain tab")
	_click(snow._back)
	_check(not snow.visible and index.visible, "pointer return")
	_pad(JOY_BUTTON_X)
	_check(snow.visible and not _reader._spread.visible, "the pad reads the insert, not the colophon")
	_reader.close_log()
	_check(not get_tree().paused and StoryLogManager.bookmark == "" and not SaveSystem.has_save(),
		"close an empty book without creating a journey")
	StoryLogManager.record_terrain("track", SITES.track)
	_check(SaveSystem.save(), "bank two discoveries without a letter")
	var safe := SaveSystem._read_slot()
	_reader.open_log()
	_pad(JOY_BUTTON_DPAD_RIGHT)
	GameManager.gold += 10
	StoryLogManager.record_terrain("track", SITES.track, "wax_climb")
	_reader.close_log()
	safe.story_log.snow_notes.bookmark = "track"
	_check(SaveSystem._read_slot() == safe, "a letterless ribbon moves without banking progress")
	SaveSystem.apply_progress(SaveSystem._read_slot(), true)
	_reader.open_log()
	_check(snow._kind == "track" and not snow._notes[0].visible, "reopen the saved letterless leaf")
	_reader.close_log()
	StoryLogManager.record_entry("unbanked", "新信", "雪停了。", "雪棚", "纸条", false)
	_notes.bookmark = "thin_ice"
	SaveSystem.save_bookmark()
	safe.story_log.snow_notes.bookmark = "thin_ice"
	_check(SaveSystem._read_slot() == safe, "a snow ribbon never banks an unsaved letter or its unread seal")
	StoryLogManager.reset()


func _check_spreads() -> void:
	for kind in SITES:
		StoryLogManager.record_terrain(kind, SITES[kind])
		for event in Notes.LEAVES[kind].after:
			StoryLogManager.record_terrain(kind, SITES[kind], event)
	StoryLogManager.record_terrain("track", "回程", "slope_turn")
	_reader.open_log()
	var snow := _reader._snow
	var atlas: Image = snow._painting.texture.atlas.get_image()
	_check(atlas != null, "the imported paintings decode")
	for i in SITES.size():
		if i > 0:
			_pad(JOY_BUTTON_RIGHT_SHOULDER)
		await _settle()
		var kind: String = SITES.keys()[i]
		var tile := PLATES.find(kind)
		var origin := Vector2(tile % 4, floori(tile / 4.0)) * 443.5
		var plate := snow._painting.texture as AtlasTexture
		_check(plate and plate.filter_clip and plate.atlas.resource_path.ends_with("snowfield_plates.webp")
			and plate.atlas.get_size() == Vector2(1774, 887)
			and plate.region == Rect2(origin, Vector2.ONE * 443.5).grow(-3), "isolated art " + kind)
		if atlas:
			var shades := {}
			for x in range(36, 420, 52):
				for y in range(36, 420, 52):
					shades[atlas.get_pixelv(Vector2i(origin) + Vector2i(x, y)).to_rgba32()] = true
			_check(shades.size() > 12, "illustrated cell " + kind)
		_check(snow._kind == kind and snow._title.text == Notes.LEAVES[kind].title
			and snow._site.text == SITES[kind] and snow._next.visible == (i < SITES.size() - 1)
			and snow._previous.visible == (i > 0), "turn in encounter order " + kind)
		var boxes: Array[Rect2] = []
		for item: Control in [snow._painting, snow._site, snow._title, snow._opening, snow._notes[0],
				snow._notes[1], snow._previous, snow._next, snow._back]:
			if not item.visible:
				continue
			var box := item.get_global_rect()
			_check(snow.get_global_rect().encloses(box), "within the book " + kind)
			for other in boxes:
				_check(not box.intersects(other), "no overlaps " + kind)
			boxes.append(box)
			if item is Label:
				_check(item.get_line_count() == item.get_visible_line_count(), "legible " + item.text)
		var written := _notes.postscripts(kind)
		for j in snow._notes.size():
			var line := snow._notes[j]
			_check(line.visible == (j < written.size()) and (not line.visible or line.text.replace("\n", "") == written[j]),
				"only earned lines " + kind)
		if kind == "thin_ice":
			await _check_presentation()
	_pad(JOY_BUTTON_DPAD_UP)
	_check(_reader.visible and snow._kind == "cornice", "pad Up turns back, never closes the book")
	_pad(JOY_BUTTON_A)
	_check(snow._kind == "scree", "confirm turns forward")
	_pad(JOY_BUTTON_A)
	_check(not snow.visible and _reader.visible, "confirm ends the insert")
	_reader.close_log()


func _check_presentation() -> void:
	var snow := _reader._snow
	var host := _reader._ledger.get_parent() as Control
	var original := host.size
	host.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	for frame in [Vector2(800, 450), Vector2(1024, 768), Vector2(1920, 1080), Vector2(2160, 900)]:
		host.size = frame
		await get_tree().process_frame
		var print_rect := snow._painting.get_global_rect()
		_check(host.get_global_rect().encloses(print_rect) and is_equal_approx(print_rect.size.x, print_rect.size.y)
			and host.get_global_rect().encloses(snow._back.get_global_rect())
			and host.get_global_rect().encloses(snow._next.get_global_rect()), "fit both leaves at " + str(frame))
	host.size = original
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var locale := TranslationServer.get_locale()
	var translated := Translation.new()
	translated.locale = "en"
	translated.add_message("薄冰", "Thin ice")
	translated.add_message("冻浦码头", "Frost Quay")
	translated.add_message(Notes.LEAVES.thin_ice.line, "Bubbles raced my ski tips.")
	translated.add_message(Notes.LEAVES.thin_ice.after.crossed, "The cracks were still catching up.")
	TranslationServer.add_translation(translated)
	TranslationServer.set_locale("en")
	await get_tree().process_frame
	_check(snow._title.text == "Thin ice" and snow._site.text == "Frost Quay"
		and snow._opening.text == "Bubbles raced my ski tips." and snow._notes[0].text == "The cracks were still catching up.",
		"translate the visible spread without a page turn")
	TranslationServer.remove_translation(translated)
	TranslationServer.set_locale(locale)
	await get_tree().process_frame
	_check(snow._kind == "thin_ice" and snow._site.text == "冻浦码头"
		and _notes.pages.thin_ice.events == ["crossed"], "translation does not change evidence")


func _check_bookmark() -> void:
	StoryLogManager.reset()
	StoryLogManager.record_terrain("ice", SITES.ice)
	StoryLogManager.record_terrain("wind", SITES.wind)
	StoryLogManager.record_entry("mentor_departure_warning", "旧信", "过了桥，我又听见了铃。\n".repeat(25),
		"雪棚", "纸条", false)
	_reader.open_log()
	_reader._move(1)
	var index := _reader._index
	var snow := _reader._snow
	_check(_reader._detail_body.sheet == 1 and index._count.text.ends_with("1 / 72")
		and index._tabs[Index.PERSONAL].visible, "the old binding still has 72 places")
	_check(SaveSystem.save(), "save the continuation")
	var safe := SaveSystem._read_slot()
	GameManager.gold += 10
	_click(index._tabs[Index.PERSONAL])
	_check(index._snow.is_visible_in_tree() and index._slots.is_empty() and not index._count.visible,
		"the personal tab works without legacy loose letters")
	_click(index._snow)
	await _settle()
	_click(snow._next)
	_press(KeybindManager.get_primary_event("open_pack"))
	_check(snow.visible and snow._kind == "wind" and _reader._choice == "mentor_departure_warning",
		"the jump-to-unread key cannot select a letter behind an insert")
	_pad(JOY_BUTTON_B)
	_check(_reader._detail_body.sheet == 1 and _reader._index._volume == 0 and _reader._entry.visible,
		"back restores both leaves")
	_reader.close_log()
	safe.story_log.snow_notes.bookmark = "wind"
	_check(SaveSystem._read_slot() == safe, "closing only moves the independent ribbon")
	SaveSystem.apply_progress(SaveSystem._read_slot(), true)
	for i in Index.CAPACITY:
		StoryLogManager.record_entry("loose%d" % i, "旧信", "灯亮了。", "山脚", "纸条", false, false)
	var marks := StoryLogManager.unread.duplicate()
	get_tree().paused = true
	_reader.open_log()
	_pad(JOY_BUTTON_DPAD_DOWN)
	_check(index._snow.is_visible_in_tree() and index._slots.size() == Index.CAPACITY
		and _reader._detail_body.sheet == 1, "pad navigation reaches the insert without selecting a loose page")
	for mode in 2:
		for mark in index._marks:
			_check(not mark.get_global_rect().intersects(index._snow.get_global_rect()), "tab clears all marks")
		index.toggle_index()
	_pad(JOY_BUTTON_A)
	await _settle()
	_check(snow.visible and snow._kind == "wind", "restore the insert bookmark after loading")
	_pad(JOY_BUTTON_LEFT_SHOULDER)
	_pad(JOY_BUTTON_B)
	_check(StoryLogManager.unread == marks and _reader._detail_body.sheet == 1,
		"the insert never clears unrelated seals")
	_reader.close_log()
	_check(get_tree().paused, "leave an underlying pause menu paused")
	get_tree().paused = false
	var hints: bool = TrailOptions.values.input_hints
	TrailOptions.values.input_hints = false
	_reader.open_log()
	_key(KEY_DOWN)
	_check(index._snow.is_visible_in_tree() and not _reader._keys.visible, "respect hidden input hints")
	_key(KEY_ENTER)
	_key(KEY_PAGEDOWN)
	_check(snow.visible and snow._kind == "wind", "keyboard acceptance and page down")
	_key(KEY_PAGEUP)
	_key(KEY_ESCAPE)
	_check(not snow.visible and _reader.visible and _reader._detail_body.sheet == 1 and _notes.bookmark == "ice",
		"keyboard page up and escape return to the same letter")
	_key(KEY_DOWN)
	_key(KEY_J)
	_check(snow.visible, "the existing chapter key opens the insert")
	StoryLogManager.deserialize({})
	_check(not snow.visible and not index._snow.visible and not index._tabs[Index.PERSONAL].visible
		and _reader._detail_title.text == "空白页", "an empty profile never shows the previous rider's insert")
	_reader.close_log()
	TrailOptions.values.input_hints = hints


func _check_directory() -> void:
	StoryLogManager.record_terrain("powder", SITES.powder)
	var original := "mentor_departure_warning"
	StoryLogManager.record_entry(original, "旧信", "过了桥，我又听见了铃。\n".repeat(25), "雪棚", "纸条", false)
	for volume in [1, 3]:
		StoryLogManager.record_entry(Story.VOLUMES[volume].slots[0], "新信", "灯亮了。", "山脚", "纸条", false, false)
	_reader.open_log()
	_reader._move(1)
	var sealed := StoryLogManager.unread.duplicate()
	_check(sealed.size() >= 2 and _reader._detail_body.sheet == 1, "start on a continuation with sealed volumes")
	for tab in [1, 3, Index.PERSONAL]:
		_pad(JOY_BUTTON_DPAD_DOWN)
		_check(_reader._index._volume == tab and StoryLogManager.unread == sealed
			and StoryLogManager.bookmark == original, "browse without opening volume " + str(tab))
	_pad(JOY_BUTTON_A)
	_check(_reader._snow.visible, "read terrain past multiple bound volumes")
	_pad(JOY_BUTTON_B)
	_check(_reader._index._volume == 0 and _reader._detail_body.sheet == 1
		and StoryLogManager.unread == sealed, "return to both original leaves and preserve every seal")
	_key(KEY_DOWN)
	_key(KEY_ESCAPE)
	_check(_reader.visible and _reader._index._volume == 0 and StoryLogManager.unread == sealed,
		"cancel directory browsing without changing the letter")
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	var selected: String = Story.VOLUMES[1].slots[0]
	_check(StoryLogManager.bookmark == selected and not StoryLogManager.unread.has(selected)
		and StoryLogManager.unread.has(Story.VOLUMES[3].slots[0]), "confirm opens just the selected volume")
	_reader.close_log()
