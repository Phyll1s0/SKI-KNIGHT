extends "res://tests/SkiTraversalAudit.gd"

const Ink := preload("res://scripts/ui/SummitUI.gd")
const Art := preload("res://scripts/ui/MedalInk.gd")
const Survey := preload("res://scripts/systems/AchievementSurvey.gd")
var events: Array[String] = []


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-") or SaveSystem.has_save():
		get_tree().quit(2)
		return
	Achievements.unlocked.connect(func(id): events.append(id))
	_check_catalogue()
	await _check_title()
	_check_damaged_slot()
	_check_slots()
	_check_patrol_index()
	await _check_ride()
	for reason in failures:
		push_error("ACHIEVEMENTS: " + reason)
	if failures.is_empty():
		print("ACHIEVEMENTS_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _check_catalogue() -> void:
	var catalogue = Achievements.survey
	_expect(Achievements.earned.is_empty(), "clean player starts with no medals")
	_expect(Art.PAGES.size() == 2 and Achievements.MEDALS.size() == 23, "the second sheet extends the original twenty")
	_expect(Art.icon(19).atlas == Art.SHEET and Art.icon(20).atlas == Art.ENDINGS,
		"the last old stamp and first new stamp sit on separate sheets")
	for i in Achievements.MEDALS.size():
		var medal: Array = Achievements.MEDALS[i]
		_expect(Achievements.index_of(medal[0]) == i, "distinct id " + medal[0])
		_expect(Ink.title_face(medal[1]) == Ink.BRUSH_FACE, "one typeface for " + medal[1])
		_expect(Achievements.concealed(medal[0]) == (i >= 15), "conceal the last row and all ending seals")
		var art := Art.icon(i)
		_expect(Rect2(Vector2.ZERO, art.atlas.get_size()).encloses(art.region), "unclipped enamel")
	var tally: Dictionary = catalogue.measure({"story_flags": [], "skills": "old",
		"snow_oaths": {"unlocked": [SnowOathManager.OATH_ORDER[1], SnowOathManager.OATH_ORDER[1], "fake"]}})
	_expect(tally.oaths == Vector2i(1, 15) and tally.summit == Vector2i(0, 8), "count unique valid entries only")
	var old: Dictionary = catalogue.measure({"evolution_count": 3, "story_flags": {}})
	var legacy := catalogue.measure({"story_flags":{"descent_homecoming_complete": true},
		"story_log":{"entries":{"home_negatives":{"body":"旧底片"}}}})
	_expect(not legacy.ending_aurora.x and not legacy.white_night_echo.x,"an old negative does not prove either deed")
	_expect(old.boss2_defeated.x == 1 and old.boss3_defeated.x == 0, "do not presume the third lock in modern slots")
	var page: String = catalogue.pages[0]
	var book: Dictionary = catalogue.measure({"story_log": {"entries": {page: {"id": page, "body": " "}}}})
	_expect(book.pages.x == 0, "an empty page is not a story")


func _check_patrol_index() -> void:
	var index: Dictionary = Survey.PATROLS.data
	_expect(index.size() == Survey.Mountain.BOOKS.size(), "one achievement index per patrol circuit")
	for zone in Survey.Mountain.BOOKS:
		var path := "res://scripts/patrol/%sBook.gd" % Survey.Mountain.BOOKS[zone]
		_expect(not ResourceLoader.has_cached(path), "the menu and slot reads do not need " + path)
		var book = load(path).new()
		var rooms: Array = book.routes.keys()
		var objects := []
		for route in book.routes.values():
			for stop in route.stops:
				if stop.kind != "plate" and book.collectables.has(stop.flag):
					objects.append(stop.flag)
		rooms.sort()
		objects.sort()
		var live := {"rooms": rooms, "objects": objects}
		if index.get(zone) != live:
			_expect(false, "refresh %s in achievement_targets.json:\n%s" % [zone, JSON.stringify(live, "\t")])


func _check_title() -> void:
	var menu = preload("res://scenes/ui/MainMenu.tscn").instantiate()
	get_tree().root.add_child(menu)
	get_tree().current_scene = menu
	var entry := menu.get_node("MainButtons/AchievementsBtn") as Button
	var book = menu.get_node("AchievementsPage")
	entry.pressed.emit()
	_expect(not book.visible and entry.disabled, "opening guard applies to the book")
	await _frames(40)
	entry.grab_focus()
	await _key(KEY_ENTER)
	_expect(book.visible and not menu.main_buttons.visible and book.buttons[0].has_focus(), "enter from main menu")
	await _key(KEY_RIGHT)
	_expect(book.selected == 1, "keyboard right")
	for i in 3:
		await _pad(JOY_BUTTON_DPAD_DOWN)
	_expect(book.selected == 16 and book._detail.text.is_empty() and book._heading.text == "隐藏成就",
		"gamepad lands on a sealed entry")
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	_expect(book.buttons[20].has_focus() and not book.buttons[16].is_visible_in_tree() and book._detail.text == "",
		"shoulder opens a sealed spread without spilling the requirements")
	await _key(KEY_LEFT)
	_expect(book.selected == 22 and book._portrait.texture.atlas != Art.ENDINGS, "three medallions wrap on their own page")
	await _key(KEY_PAGEUP)
	_expect(book.buttons[16].has_focus() and not book.buttons[22].is_visible_in_tree(), "page up remembers the old row")
	_expect(book._portrait.texture.atlas != Art.SHEET, "no image spoiler")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_expect(book._next.has_focus(), "bottom row reaches the page turn")
	await _key(KEY_ENTER)
	_expect(book.buttons[22].has_focus(), "turn to endings without a shoulder button")
	await _key(KEY_DOWN)
	_expect(book._previous.has_focus(), "the last page points back")
	await _key(KEY_ENTER)
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	_expect(book._leave.has_focus(), "reach the return command")
	await _key(KEY_UP)
	await _key(KEY_UP)
	_expect(book.buttons[16].has_focus(), "resume from the last inspected medal")
	for i in book.buttons.size():
		if i == 20:
			await _key(KEY_PAGEDOWN)
			_expect(book.selected == 22, "page down remembers the ending seal")
		var button: Button = book.buttons[i]
		button.grab_focus()
		await _frames(1)
		_expect(Rect2(64, 60, 540, 590).encloses(button.get_rect()), "inside the left page")
		_expect(book._detail.get_line_count() <= 2, "short description")
		_expect(book._checklist.visible == (i == 9), "only summit reveals the checklist")
		_expect(book._heading.get_theme_font("font") == Ink.BRUSH_FACE, "brush survives page change")
	await _pad(JOY_BUTTON_B)
	_expect(not book.visible and entry.has_focus() and get_tree().current_scene == menu, "one press closes just the book")
	get_tree().current_scene = self
	menu.queue_free()
	await _frames(2)


func _complete() -> Dictionary:
	var flags := {"descent_homecoming_complete": true}
	for id in Achievements.survey.targets + Survey.KEEPERS:
		flags[id] = true
	for slot in EquipmentManager.REFITS:
		for rank in range(1, EquipmentManager.refit_limit(slot) + 1):
			flags[EquipmentManager._refit_flag(slot, rank)] = true
	var entries := {}
	for id in Achievements.survey.pages:
		entries[id] = {"id": id, "body": "A page"}
	var rooms := {}
	for path in Achievements.survey.rooms:
		rooms[path] = {}
		for id in Achievements.survey.rooms[path]:
			rooms[path][id] = true
	var skills := {}
	for id in Survey.SKILLS:
		skills[id] = true
	return {"story_flags": flags, "discovered_rooms": rooms, "story_log": {"entries": entries},
		"skills": skills, "snow_oaths": {"unlocked": SnowOathManager.OATH_ORDER}, "equipment_progress": Survey.GEAR}


func _store(slot: int, data: Dictionary) -> void:
	var path := SaveSystem.slot_path(slot)
	_expect(SaveSystem.replace_file(path, JSON.stringify(data).to_utf8_buffer()) == OK, "fixture on disk")


func _check_damaged_slot() -> void:
	var oaths := SnowOathManager.OATH_ORDER
	var data := {
		"story_flags": {"boss1_defeated": 1, "boss2_defeated": 2, "boss3_defeated": 0},
		"skills": {"parallel_skiing": true, "ice_blade": ["bad"]},
		"discovered_rooms": {"res://scenes/maps/TestMap.tscn": {"training_yard": 1.0, "training_ridge": "false"}},
		"snow_oaths": {"unlocked": {oaths[0]: 1, oaths[1]: -1, oaths[2]: 0}},
	}
	_store(1, data)
	var before := FileAccess.get_sha256(SaveSystem.slot_path(1))
	# A fractional slot must not claim a medal before the original file
	# can be credited. Whole numbers encoded as JSON floats remain valid.
	var archive := {"boss1_defeated": 4.5, "boss2_defeated": "3", "boss3_defeated": true,
		"answer": 1.0, "edge": 5.0, "break": 0, "double_cut": 6}
	_expect(SaveSystem.replace_file(Achievements.ARCHIVE, JSON.stringify(archive).to_utf8_buffer()) == OK,
		"write a mixed medal archive")
	Achievements._load_archive()
	_expect(Achievements.earned == {"answer": 1, "edge": 5}, "medal slots must be whole numbers in range")
	Achievements._backfill()
	Achievements.earned.clear()
	Achievements._load_archive()
	_expect(events.is_empty() and Achievements.earned == {"boss1_defeated": 1, "answer": 1, "edge": 5},
		"bad switches cannot leave permanent medals in the archive")
	_expect(FileAccess.get_sha256(SaveSystem.slot_path(1)) == before, "do not repair a slot during backfill")
	var tally := Achievements.progress(false)
	_expect(tally.rooms.x == 1 and tally.skills.x == 1 and tally.oaths.x == 1,
		"count only valid saved switches, including legacy numeric ones")
	data.story_flags.boss2_defeated = "false"
	data.evolution_count = 1
	var untouched := data.duplicate(true)
	tally = Achievements.survey.measure(data)
	_expect(tally.get("boss2_defeated") == Vector2i(0, 1) and data == untouched,
		"malformed keeper switches do not throw or mutate the source")


func _check_slots() -> void:
	var complete := _complete()
	var partial := complete.duplicate(true)
	partial.story_flags.erase("descent_homecoming_complete")
	_expect(Achievements.survey.measure(partial).home.x == 0, "defeating the king alone is not homecoming")
	partial.story_flags.descent_homecoming_complete = true
	partial.story_flags.erase("coat_copper")
	partial.story_flags.unknown_cache = true
	_store(1, partial)
	_store(2, {"story_flags": {"coat_copper": true}})
	_store(5, {"evolution_count": 3})
	var original := FileAccess.get_sha256(SaveSystem.slot_path(1))
	Achievements._backfill()
	_expect(events.is_empty() and Achievements.earned.get("home") == 1, "silent backfill")
	_expect(Achievements.progress(false).objects == Vector2i(137, 138), "unrelated flags are not spare objects")
	_expect(not Achievements.earned.has("summit"), "no completion by mixing two saves")
	_expect(FileAccess.get_sha256(SaveSystem.slot_path(1)) == original, "backfill is read only")
	SaveSystem.select_slot(5)
	var old := Achievements.progress(false)
	_expect(old.boss3_defeated.x == 1 and old.final_boss_defeated.x == 0 and old.rooms.x == 0, "slot five legacy evolution")
	var before_drives := complete.duplicate(true)
	var new_rooms := {"RimeWorks": "wheel_loft", "WindAbbey": "wind_clutch", "ChimeFault": "chain_drum"}
	for area in new_rooms:
		before_drives.discovered_rooms["res://scenes/maps/%s.tscn" % area].erase(new_rooms[area])
	var missing := Achievements.survey.measure(before_drives)
	_expect(missing.rooms.y - missing.rooms.x == 3 and missing.summit.x == missing.summit.y - 1,
		"the lower stations do not also discover the three upper controls")
	_store(5, before_drives)
	Achievements._backfill()
	_expect(not Achievements.earned.has("summit"), "no new medal until the upper controls are explored")
	_store(5, complete)
	Achievements._backfill()
	_expect(Achievements.earned.get("summit") == 5 and Achievements.earned.get("home") == 1,
		"one real checklist, first slot preserved")
	_expect(events.is_empty() and not Achievements.earned.has("return_ice"), "no fabricated combat from a save")
	_store(5, before_drives)
	Achievements.earned.clear()
	Achievements._load_archive()
	Achievements._backfill()
	_expect(Achievements.earned.get("summit") == 5 and Achievements.progress(false).rooms == missing.rooms,
		"the medal stays earned while the route now has unexplored galleries")
	_store(5, {})
	Achievements.earned.clear()
	Achievements._load_archive()
	_expect(Achievements.earned.get("summit") == 5 and Achievements.progress(false).summit.x == 0,
		"overwriting a journey leaves the local gallery intact")
	SaveSystem.select_slot(3)


func _check_ride() -> void:
	var map := preload("res://scenes/maps/TestMap.tscn").instantiate()
	map.area_title = ""
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	await _frames(30)
	var original := FileAccess.get_sha256(Achievements.ARCHIVE)
	GameManager.developer_mode_enabled = true
	GameManager.set_story_flag("moon_song_returned")
	Achievements.on_return_hit()
	await _frames(4)
	_expect(Achievements.progress(true).moon_song_returned.x == 0 and events.is_empty(), "no test flight in the book")
	_expect(FileAccess.get_sha256(Achievements.ARCHIVE) == original, "lab cannot write the archive")
	GameManager.set_story_flag("moon_song_returned", false)
	GameManager.developer_mode_enabled = false
	map.get_node("HUD").show_echo("门开着。")
	GameManager.set_story_flag("moon_song_returned")
	await _frames(3)
	Achievements.on_return_hit()
	Achievements.on_return_hit()
	await _frames(10)
	var notice = Achievements.get_node("Notice")
	_expect(not notice.visible and map.get_node("HUD/Echo").visible, "a medal waits for the story line")
	await _frames(240)
	_expect(not map.get_node("HUD").has_node("Echo") and not notice.visible, "leave a beat for an immediate departure")
	await _frames(17)
	await _redraw()
	_expect(events == ["moon_song_returned", "return_ice"] and notice.visible, "single queued toast per achievement")
	_expect(not get_tree().paused and not SaveSystem.has_save(), "cosmetic rewards neither pause nor create a journey")
	var chart := map.get_node("HUD/Minimap/Panel") as Control
	chart.show()
	_expect(notice._title.get_theme_font("font") == Ink.PRINT_FACE
			and notice._banner.get_global_rect().encloses(notice._title.get_global_rect()), "medal caption in print")
	var caption: Label = notice._caption
	var title: Label = notice._title
	var px := title.get_theme_font_size("font_size")
	_expect(caption.get_theme_font("font") == Ink.PRINT_FACE and caption.get_theme_font_size("font_size") >= 22
		and px >= 26, "two readable sizes in the corner")
	_expect(notice._banner.get_global_rect().encloses(caption.get_global_rect())
		and not caption.get_rect().intersects(title.get_rect()), "announcement above the medal name %s %s" % [
		caption.get_rect(), title.get_rect()])
	for medal in Achievements.MEDALS:
		var width := Ink.PRINT_FACE.get_string_size(medal[1], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		_expect(title.position.x + width <= 240.0, "medal text clear of the ribbon cut " + medal[0])
	var age: float = notice._elapsed
	await _frames(15)
	_expect(not notice.visible and notice._elapsed == age, "a medal pauses behind the pocket map")
	chart.hide()
	await _redraw()
	_expect(notice.visible, "the medal resumes when the chart folds")
	await _key(KEY_ESCAPE)
	var pause = get_tree().get_first_node_in_group("pause_menu")
	var button := pause.get_node("VBox/AchievementsBtn") as Button
	button.grab_focus()
	await _key(KEY_ENTER)
	var book = pause.get_node("AchievementsPage")
	_expect(get_tree().paused and book.visible and not notice.visible, "no toast over the paused book")
	book.buttons[15].grab_focus()
	_expect(book._heading.text == Achievements.MEDALS[15][1] and book._portrait.texture.atlas == Art.SHEET,
		"achievement newly revealed")
	await _key(KEY_ESCAPE)
	_expect(get_tree().paused and not book.visible and button.has_focus(), "escape returns to pause, not the slope")
	await _pad(JOY_BUTTON_B)
	await _frames(5)
	_expect(not get_tree().paused and notice.visible, "the banner resumes on the slope")
	await _frames(325)
	_expect(not notice.visible and not notice.is_processing(), "notices clear and become idle")


# At low frame rates several physics ticks can finish before UI input is dispatched.
func _redraw() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func _pad(index: JoyButton) -> void:
	for pressed in [true, false]:
		var button := InputEventJoypadButton.new()
		button.button_index = index
		button.pressed = pressed
		Input.parse_input_event(button)
		await _redraw()


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = pressed
		Input.parse_input_event(key)
		await _redraw()
