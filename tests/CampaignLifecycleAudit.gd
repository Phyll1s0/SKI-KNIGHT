extends "res://tests/SkiTraversalAudit.gd"

const MENU := "res://scenes/ui/MainMenu.tscn"
const INTRO := "res://scenes/ui/NewGameIntro.tscn"
const CABIN := "res://scenes/maps/IntroCabin.tscn"
const PEAK := "res://scenes/maps/SnowyPeak.tscn"
const VILLAGE := "res://scenes/maps/EndingVillage.tscn"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-") or SaveSystem.has_save():
		push_error("An empty disposable QA profile is required")
		get_tree().quit(2)
		return
	# Previews can inspect a menu or a room with a rider without entering the tree.
	var count := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	for source in [preload(MENU), preload("res://scenes/ui/PauseMenu.tscn"), preload(CABIN)]:
		var preview: Node = source.instantiate()
		preview.free()
		_expect(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) == count,
			"no orphan nodes from " + source.resource_path)
	var menu = load(MENU).instantiate()
	get_tree().root.add_child(menu)
	get_tree().current_scene = menu
	await _frames(70)
	_check_cover(menu)
	menu.start_btn.pressed.emit()
	var picker = menu.picker
	var slots: VBoxContainer = picker.slots
	_expect(slots.is_visible_in_tree() and slots.get_child_count() == 5 and slots.get_child(0).has_focus()
		and not slots.get_child(3).visible and picker.footer.visible, "Start shows the first three journeys")
	await _frames(3)
	_check_menu_type(slots, [picker._place, picker._number, picker.turn, picker.back_button], true)
	slots.get_child(4).pressed.emit()
	_expect(not SceneManager.is_transitioning() and SaveSystem.active_slot == 1, "hidden slots cannot start a journey")
	picker.turn.pressed.emit()
	slots.get_child(4).grab_focus()
	picker.back_button.pressed.emit()
	_expect(SaveSystem.active_slot == 1 and not SceneManager.is_transitioning()
		and menu.start_btn.has_focus(), "preview and back keep the original slot")
	menu.start_btn.pressed.emit()
	picker.turn.pressed.emit()
	_check_changed_slots(picker)
	SaveSystem.select_slot(5)
	GameManager.gold = 23
	for bad in [{}, {"gold": 78}, {"current_scene": CABIN, "equipment": []}, {"current_scene": "res://scenes/maps/Removed.tscn"}]:
		var bytes := JSON.stringify(bad).to_utf8_buffer()
		_expect(SaveSystem._replace_slot(bytes) == OK, "write malformed fixture")
		_expect(SaveSystem.slot_label(5) == "无法读取", "invalid slot is not a journey")
		picker.open()
		_expect(not picker._plate.visible and picker._plate.texture == null, "no destination shown for unreadable slots")
		slots.get_child(4).pressed.emit()
		_expect(slots.get_child(4).has_focus() and picker._place.text.contains("保留") and not SceneManager.is_transitioning(),
			"an unreadable slot never starts a fresh run")
		_expect(GameManager.gold == 23 and not SceneManager.is_transitioning(), "reject a bad journey before changing live state")
		_expect(FileAccess.get_file_as_bytes(SaveSystem.SAVE_PATH) == bytes, "failed continue preserves the file")
		if SceneManager.is_transitioning(): break
	_check_slot_art(picker)
	SaveSystem.delete_save()
	picker._back()
	var controls = menu.get_node("GamepadSettings")
	controls.open_panel()
	await _frames(4)
	_expect(not get_tree().paused and controls.visible, "the gamepad guide does not freeze the main menu")
	controls.close_panel()
	var prelude := SoundManager._music
	menu.start_btn.pressed.emit()
	_expect(slots.get_child(4).has_focus(), "slot five automatically opens the second page")
	picker.turn.pressed.emit()
	var opening := SaveSystem.slot_path(1) + ".pending"
	_expect(DirAccess.make_dir_absolute(opening) == OK, "block the first write to an empty slot")
	slots.get_child(0).pressed.emit()
	_expect(SaveSystem.active_slot == 5 and not SceneManager.is_transitioning()
		and not FileAccess.file_exists(SaveSystem.slot_path(1)) and SaveSystem._pending.is_empty()
		and picker._place.text.contains("无法") and slots.get_child(0).has_focus(),
		"a failed first write must leave the player in the previous slot with a visible retry")
	_expect(DirAccess.remove_absolute(opening) == OK, "unblock the first cabin save")
	slots.get_child(0).pressed.emit()
	var first := SaveSystem.read_slot(1)
	_expect(SaveSystem._can_resume(first) and first.get("current_scene") == CABIN
		and first.get("story_flags", {}).get(preload("res://scripts/patrol/PatrolLinks.gd").FRESH, false),
		"the opening of a new slot already has a resumable cabin")
	_expect(SaveSystem.active_slot == 1 and SceneManager.is_transitioning()
		and not menu.main_buttons.visible, "one empty-slot press goes straight to the intro")
	slots.get_child(2).pressed.emit()
	_expect(SaveSystem.active_slot == 1, "a second press during the fade cannot switch journeys")
	await _frames(110)
	if not _at(INTRO): return
	_expect(ResourceLoader.has_cached(CABIN), "the cabin is ready before the opening line fades")
	await _frames(290)
	if not _at(CABIN): return
	_expect(SoundManager._music == prelude and SoundManager._score_key == "MainMenu", "carry the prelude into the cabin")
	_check_departure_kit()
	for file in ["summit_workshops.png", "bell_chronicle.webp", "return_summit.webp"]:
		_expect(not ResourceLoader.has_cached("res://assets/generated/backgrounds/" + file), "defer " + file)
	var cabin = get_tree().current_scene
	GameManager.gold = 37
	# Simulate the previous build: a claimed compass, but no vitality bonus yet.
	GameManager.story_flags[GameManager.GUIDE_COMPASS] = true
	_expect(cabin.get_node("SavePointStart").rest_and_save(), "rest at actual cabin checkpoint")
	var registry := cabin.get_node("HUD/Minimap").get("_points") as Array
	var marks := {}
	for point in registry:
		if point.kind=="savepoint": marks[point.key] = true
	_expect(not marks.is_empty(),"cabin has a camp stamp")
	GameManager.sighted_places[CABIN] = marks.duplicate()
	SaveSystem.save_room_progress_only()
	NotificationManager.show_item_acquired("霜铁", "", "霜铁 +1")
	NotificationManager.show_item_acquired("雪镜", "")
	var pause = cabin._get_pause_menu()
	var original := FileAccess.get_file_as_bytes(SaveSystem.SAVE_PATH)
	var pending := SaveSystem.SAVE_PATH + ".pending"
	_expect(DirAccess.make_dir_absolute(pending) == OK, "block rest and exit writes")
	var fire = cabin.get_node("SavePointStart")
	fire.rest_and_save()
	_expect(fire._saved_feedback == 0.0, "a failed rest must not claim a save")
	pause.open_menu()
	pause._on_menu_pressed()
	_expect(pause.visible and get_tree().paused and not SceneManager.is_transitioning(), "blocked save keeps the journey paused")
	_expect(original == FileAccess.get_file_as_bytes(SaveSystem.SAVE_PATH), "blocked exit keeps last good save")
	await _frames(3)
	_check_menu_type(pause.get_node("VBox"))
	_expect(DirAccess.remove_absolute(pending) == OK, "allow retry")
	await _frames(210)
	_expect(get_tree().paused and pause.visible and pause.get_node("VBox/Title").text == "暂停"
			and not SceneManager.is_transitioning(), "automatic recovery clears the error without taking over the menu")
	_check_early_recovery(pause, pending)
	pause._on_menu_pressed()
	await _frames(90)
	if not _at(MENU): return
	_expect(not NotificationManager.is_busy() and NotificationManager._queue.is_empty()
		and NotificationManager.last_entry.is_empty(), "neither an active nor a pending pickup survives the menu")
	menu = get_tree().current_scene
	var saved := FileAccess.get_file_as_bytes(SaveSystem.SAVE_PATH)
	for slot in range(2,6):
		SaveSystem.select_slot(slot)
		GameManager.gold = slot*11
		GameManager.sighted_places.clear()
		SaveSystem.save()
		_check_interruption()
		SaveSystem.save_room_progress_only()
		_expect(not FileAccess.file_exists(SaveSystem.SAVE_PATH + ".pending"), "retry replaces partial staging file")
		SaveSystem.save_equipment_drops_only()
	for slot in range(2,6):
		var record: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.slot_path(slot)))
		_expect(record.sighted_places.is_empty(), "no ink shared with slot %d"%slot)
		_expect(record.gold==slot*11,"slot %d retains its own journey"%slot)
	SaveSystem.delete_save()
	_expect(not SaveSystem.has_save(),"deleting slot five leaves slot one untouched")
	menu.start_btn.pressed.emit()
	picker = menu.picker
	slots = picker.slots
	_expect(slots.get_child(4).has_focus() and not slots.get_child(0).visible, "restore the last page")
	picker.turn.pressed.emit()
	_expect(picker.restart.visible and not saved.is_empty() and SaveSystem.active_slot == 5
		and not SceneManager.is_transitioning(), "preview keeps the active save until the rider chooses")
	picker.restart.pressed.emit()
	_expect(picker.overwrite.get_node("Keep").has_focus(), "overwrite defaults to Keep")
	await _frames(3)
	_check_menu_type(picker.overwrite, [picker._place, picker._number], true)
	picker.overwrite.get_node("Keep").pressed.emit()
	_expect(slots.get_child(0).has_focus() and SaveSystem.active_slot == 5
		and saved == FileAccess.get_file_as_bytes(SaveSystem.slot_path(1)), "cancel preserves save bytes and selection")
	slots.get_child(0).pressed.emit()
	_expect(SaveSystem.active_slot == 1 and SceneManager.is_transitioning(), "one press continues an existing journey")
	await _frames(90)
	if not _at(CABIN): return
	_expect(GameManager.sighted_places.get(CABIN,{}) == marks,"the chart-only save survives a real menu and slot switch")
	_expect(GameManager.gold == 37, "continued inventory matches saved run")
	_expect(GameManager.player_max_hp==112 and GameManager.player_hp==112,"legacy compass is credited on Continue")
	GameManager.set_story_flag(GameManager.HOME_COMPASS)
	# Arena mechanics and chapter traversal are covered by their own audits.
	for flag in ["boss1_defeated", "boss2_defeated", "boss3_defeated"]:
		GameManager.set_story_flag(flag, true)
	SceneManager.go_to(PEAK)
	await _frames(4)
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	get_viewport().push_input(escape)
	_expect(not get_tree().paused, "pause cannot outlive the departing cabin")
	await _frames(116)
	_expect(not get_tree().paused, "arrival without a chapter title resumes skiing")
	if not _at(PEAK): return
	var peak = get_tree().current_scene
	_expect(peak.get_node("PortalExit/TrailProp/TimberBarrier").visible, "the closed summit exit has a timber barricade")
	peak._on_exit_portal_reached(peak.get_node("Player"))
	_expect(not GameManager.has_story_flag("descent_homecoming_complete"), "summit exit locked before boss")
	peak.get_node("SnowKingBoss").take_damage(99999)
	await _frames(900)
	_expect(not peak.get_node("PortalExit/TrailProp/TimberBarrier").visible, "the timber leaves the doorway on defeat")
	_expect(GameManager.has_story_flag("final_boss_defeated") and not peak.get_node("HUD/VictoryOverlay").visible,
			"defeating the boss opens the descent, not the victory screen")
	var chart = peak.get_node("HUD/Minimap")
	chart.open_full_map()
	_expect(chart.full_map.is_open() and get_tree().paused, "the summit survey owns its pause")
	chart._stow_for_victory()
	_expect(not chart.full_map.is_open() and not get_tree().paused, "the survey releases its pause before victory")
	var exit_block := SaveSystem.SAVE_PATH + ".pending"
	var before_finish := SaveSystem.read_slot(1)
	_expect(DirAccess.make_dir_absolute(exit_block) == OK, "interrupt the finish-line save")
	peak.get_node("Player").travel_rescue_passage(peak.get_node("PortalExit").position)
	for frame in 60:
		if get_tree().has_group("victory_sequence"):
			break
		await _frames(1)
	_expect(get_tree().has_group("victory_sequence") and not get_tree().paused, "the victory lead-in runs before pause")
	var home_hp := GameManager.player_hp
	peak.get_node("Player").take_damage(9999, Vector2(7690, 865))
	_expect(GameManager.player_hp == home_hp and not GameManager.death_retry_pending, "a late hit cannot cancel homecoming")
	for action in ["open_map", "toggle_minimap"]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = true
		get_viewport().push_input(event)
		event.pressed = false
		get_viewport().push_input(event)
	_expect(not chart.full_map.is_open() and not chart.panel.visible and not get_tree().paused, "no map during the fade")
	_expect(SoundManager._get_environment_targets() == Vector2(-80,-80), "the hearth replaces the wind")
	await _frames(40)
	var overlay = peak.get_node("HUD/VictoryOverlay")
	_expect(overlay.visible and get_tree().paused and overlay.get_node("VBox/EpilogueBtn").has_focus(),
			"crossing the actual finish opens victory with the epilogue selected")
	_expect(GameManager.respawn_scene == VILLAGE and GameManager.has_story_flag("descent_homecoming_complete"),
			"victory saves homecoming before the menu choice")
	var back: Button = overlay.get_node("VBox/MenuBtn")
	var caption := back.text
	var purse := GameManager.gold
	GameManager.gold += 17
	back.pressed.emit()
	back.pressed.emit()
	_expect(get_tree().paused and not SceneManager.is_transitioning() and back.has_focus()
		and back.text != caption and not SaveSystem._retry.is_stopped() and SaveSystem.read_slot(1) == before_finish,
		"an interrupted finish must stay out of the picker with its retry still scheduled")
	_expect(DirAccess.remove_absolute(exit_block) == OK, "allow the finish to be recorded")
	back.pressed.emit()
	var arrival := SaveSystem.read_slot(1)
	_expect(back.text == caption and arrival.respawn_scene == VILLAGE and arrival.gold == purse
		and arrival.story_flags.get("descent_homecoming_complete") and SaveSystem._pending.is_empty(),
		"retry the finish exactly as it was before opening the menu")
	await _frames(90)
	if not _at(MENU): return
	menu = get_tree().current_scene
	_check_cover(menu)
	menu.start_btn.pressed.emit()
	_expect(menu.picker.slots.get_child(0).has_focus(), "homecoming preselects the saved slot")
	menu.picker.slots.get_child(0).pressed.emit()
	await _frames(650)
	if not _at(VILLAGE): return
	_expect(GameManager.player_max_hp==GameManager.expected_max_hp_for_level(GameManager.player_level) and GameManager.has_story_flag(GameManager.HOME_COMPASS),"compass bonuses survive a second load without stacking")
	var village = get_tree().current_scene
	village.get_node("Player").travel_rescue_passage(village.get_node("ReturnToPass").position)
	await _frames(190)
	if not _at("res://scenes/maps/TestMap.tscn"): return
	pause = get_tree().current_scene._get_pause_menu()
	pause.open_menu()
	pause._on_menu_pressed()
	await _frames(90)
	if not _at(MENU): return
	menu = get_tree().current_scene
	menu.start_btn.pressed.emit()
	menu.picker.restart.pressed.emit()
	menu.picker.overwrite.get_node("Replace").pressed.emit()
	var replacement := SaveSystem.read_slot(1)
	_expect(replacement.get("current_scene") == CABIN and SaveSystem._can_resume(replacement)
		and not replacement.has("sighted_places") and replacement.get("gold", 0) == 0
		and replacement.get("story_flags", {}).get(preload("res://scripts/patrol/PatrolLinks.gd").FRESH, false),
		"even closing during the opening leaves a clean, resumable cabin")
	# The intro can already exist while its fade still blocks input.
	# Wait for control to return independently of the render rate.
	if SceneManager.is_transitioning():
		await SceneManager.scene_transition_finished
	if not _at(INTRO): return
	var skip := InputEventAction.new()
	skip.action = "ui_cancel"
	skip.pressed = true
	get_viewport().push_input(skip)
	_expect(SceneManager.is_transitioning(), "skip starts the cabin transition immediately")
	skip = skip.duplicate()
	skip.pressed = false
	get_viewport().push_input(skip)
	await _frames(80)
	if not _at(CABIN): return
	_expect(GameManager.sighted_places.is_empty(),"overwriting a game starts without stamps")
	_expect(GameManager.gold == 0 and not GameManager.has_story_flag("final_boss_defeated"), "confirmed fresh game resets progress")
	_expect(GameManager.player_max_hp==100 and not GameManager.has_story_flag(GameManager.HOME_COMPASS),"fresh rider does not inherit either compass")
	_check_departure_kit()
	_check_pickup_saves(get_tree().current_scene.get_node("Player"))
	await _check_retries()
	_check_extra_records()
	_check_early_peak_camp()
	await _check_return_locks()
	SoundManager._release_all_audio_for_shutdown()
	await _frames(180)
	for issue in failures:
		push_error(issue)
	if failures.is_empty(): print("CAMPAIGN_LIFECYCLE_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))

func _check_cover(menu) -> void:
	var cover: Control = menu.main_buttons
	_expect(cover.get_node("Title").text == "踏雪骑士" and cover.get_node("Subtitle").text == "SKI KNIGHT",
		"localized title and English subtitle")
	_expect(get_window().title == cover.get_node("Subtitle").text, "window title matches the menu")
	_expect(menu.start_btn.has_focus() and menu.start_btn.text == "开始游戏" and not menu.picker.visible,
		"Start always opens the same quiet title")
	_expect(not cover.has_node("ContinueBtn") and not cover.has_node("SlotBtn"), "no duplicate journey actions on the cover")
	var center := get_viewport().get_visible_rect().get_center().x
	for key in ["Title", "Subtitle", "StartBtn", "AchievementsBtn"]:
		var item := cover.get_node(key) as Control
		_expect(absf(item.get_global_rect().get_center().x - center) < 1, key + " is centered")
	_expect(cover.get_node("SettingsBtn").position.x > center and cover.get_node("GitHubBtn").position.x > center,
		"utilities stay in the top corner")
	_check_menu_type(cover, [], true)


func _check_changed_slots(picker) -> void:
	var row: Button = picker.slots.get_child(4)
	var path := SaveSystem.slot_path(5)
	var late := JSON.stringify({"current_scene": CABIN, "gold": 29}).to_utf8_buffer()
	_expect(SaveSystem.replace_file(path, late) == OK, "write arriving slot")
	row.pressed.emit()
	_expect(SaveSystem.active_slot == 1 and not SceneManager.is_transitioning()
		and row.has_focus() and FileAccess.get_file_as_bytes(path) == late,
		"a late file is never opened or replaced by a stale empty button")
	picker.restart.pressed.emit()
	var newer := JSON.stringify({"current_scene": CABIN, "gold": 83}).to_utf8_buffer()
	_expect(SaveSystem.replace_file(path, newer) == OK, "sync during confirmation")
	picker.overwrite.get_node("Replace").pressed.emit()
	_expect(not picker.overwrite.visible and row.has_focus() and SaveSystem.active_slot == 1
		and FileAccess.get_file_as_bytes(path) == newer, "reject stale consent for a newer journey")
	var before := GameManager.gold
	var pending := path + ".pending"
	_expect(DirAccess.make_dir_absolute(pending) == OK, "block staging for an explicit restart")
	picker.restart.pressed.emit()
	picker.overwrite.get_node("Replace").pressed.emit()
	_expect(not SceneManager.is_transitioning() and row.has_focus() and picker._place.text.contains("保留")
		and SaveSystem.active_slot == 1 and FileAccess.get_file_as_bytes(path) == newer
		and GameManager.gold == before and SaveSystem._pending.is_empty(), "a failed restart never drops the old journey")
	_expect(DirAccess.remove_absolute(pending) == OK, "restore the staging directory")
	_expect(DirAccess.remove_absolute(path) == OK, "sync removes the selected file")
	row.pressed.emit()
	_expect(not SceneManager.is_transitioning() and "新旅程" in row.text and not picker.restart.visible,
		"missing continue target refreshes the picker without starting a journey")


func _check_menu_type(group: Control, captions: Array = [], entry := false) -> void:
	var viewport := get_viewport().get_visible_rect()
	const Ink := preload("res://scripts/ui/SummitUI.gd")
	var prior: Array[Rect2] = []
	for item in captions + group.get_children():
		if not (item is Label or item is Button) or not item.is_visible_in_tree() or item.text.is_empty():
			continue
		var bounds: Rect2 = item.get_global_rect()
		var pixels: int = item.get_theme_font_size("font_size")
		var face: Font = item.get_theme_font("font")
		var expected: Font = Ink.PRINT_FACE
		var minimum := 24 if entry else 28
		if item.name == "Title":
			expected = Ink.BRUSH_FACE
			if entry:
				_expect(pixels >= 96 and pixels <= 116, "leave room for the summit above the title")
		elif item.name in ["Subtitle", "Hint"]:
			minimum = 21
		elif entry and item is Button:
			_expect(pixels <= 32, "restrained lettering for " + item.text)
		if expected == Ink.PRINT_FACE and face is FontVariation and face != expected:
			_expect(face.base_font == Ink.ROMAN_FACE and not face.fallbacks.is_empty(),
				"mixed lettering for " + item.text)
		else:
			_expect(face == expected, "menu typeface for " + item.text)
		var width := face.get_string_size(item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
		if item is Button:
			width += item.get_theme_stylebox("normal").get_minimum_size().x
			_expect(bounds.size.y >= 44, "selectable height for " + item.text)
		_expect(pixels >= minimum and width <= item.size.x + 1, "readable on one line: " + item.text)
		_expect(viewport.grow(1).encloses(bounds), "menu text on screen: " + item.text)
		for rect in prior:
			_expect(not rect.intersects(bounds), "separate menu lines: " + item.text)
		prior.append(bounds)
	_expect(not prior.is_empty(), "menu labels visible in " + group.name)

# Leave the disk blocked through the first timer tick. Only the failed
# checkpoint and accepted partial writes may reach it once it recovers.
func _check_retries() -> void:
	const Rolls := preload("res://scripts/systems/SurveyRolls.gd")
	get_tree().paused = true
	SaveSystem.select_slot(5)
	GameManager.gold = 8
	_expect(SaveSystem.save(), "seed fifth journey")
	var pending := SaveSystem.SAVE_PATH + ".pending"
	var other := FileAccess.get_file_as_bytes(SaveSystem.slot_path(4))
	_expect(DirAccess.make_dir_absolute(pending) == OK, "interrupt checkpoint")
	StoryLogManager.record_entry("retry_letter", "信", "灯下。", "", "记录", false, false)
	GameManager.gold = 56
	_expect(not SaveSystem.save(), "report a blocked full save")
	GameManager.gold = 88
	GameManager.story_flags.test_unsaved = true
	StoryLogManager.bookmark = "retry_letter"
	SaveSystem.save_bookmark()
	GameManager.sighted_places[CABIN] = {"camp":true}
	SaveSystem.save_room_progress_only()
	GameManager.add_pending_equipment_drop(CABIN, Vector2(30, 40), 1, 1, "雪镜")
	SaveSystem.save_equipment_drops_only()
	_expect(not Rolls.buy(1) and GameManager.gold == 88 and not Rolls.owned(1),
			"declined purchase refunded with an earlier checkpoint pending")
	GameManager.pending_equipment_drops.clear()
	GameManager.sighted_places.clear()
	await _frames(210)
	_expect(SaveSystem._read_slot().gold == 8 and SaveSystem._retry.wait_time > 3, "back off on a second failure")
	_expect(DirAccess.remove_absolute(pending) == OK, "allow delayed checkpoint")
	await _frames(370)
	var saved := SaveSystem._read_slot()
	_expect(saved.gold == 56 and not saved.story_flags.has("test_unsaved") and not saved.story_flags.has(Rolls.FLAG % 1),
			"recover the checkpoint without later play or a rolled-back purchase")
	_expect(saved.story_log.bookmark == "retry_letter" and saved.sighted_places.has(CABIN)
			and saved.pending_equipment_drops.size() == 1, "partial writes compose on the failed checkpoint")
	_expect(DirAccess.make_dir_absolute(pending) == OK and not SaveSystem.save(), "second interruption")
	SaveSystem.select_slot(4)
	_expect(DirAccess.remove_absolute(pending) == OK, "switch and unblock")
	await _frames(205)
	_expect(FileAccess.get_file_as_bytes(SaveSystem.SAVE_PATH) == other and SaveSystem.read_slot(5).gold == 56,
			"a late retry cannot cross slots")
	SaveSystem.select_slot(5)
	_expect(DirAccess.make_dir_absolute(pending) == OK and not SaveSystem.save(), "interrupt before deletion")
	SaveSystem.delete_save()
	_expect(DirAccess.remove_absolute(pending) == OK, "unblock after deletion")
	await _frames(205)
	_expect(not SaveSystem.has_save(), "no resurrection after deletion")
	get_tree().paused = false


func _check_early_recovery(pause, pending: String) -> void:
	var recoveries := []
	var recovered := func(): recoveries.append(true)
	SaveSystem.save_recovered.connect(recovered)
	StoryLogManager.record_entry("cabin_letter", "信", "灯下。", "", "记录", false, false)
	_expect(DirAccess.make_dir_absolute(pending) == OK, "interrupt exit before a bookmark")
	pause._on_menu_pressed()
	_expect(pause.get_node("VBox/Title").text == "未能存档" and not SaveSystem._retry.is_stopped(),
		"show the blocked exit while a retry is pending")
	_expect(DirAccess.remove_absolute(pending) == OK, "restore storage before the timer fires")
	var gold := GameManager.gold
	GameManager.gold += 5
	StoryLogManager.bookmark = "cabin_letter"
	SaveSystem.save_bookmark()
	var saved := SaveSystem._read_slot()
	_expect(saved.gold == gold and saved.story_log.bookmark == "cabin_letter",
		"bookmark saves the failed checkpoint without later gold")
	_expect(get_tree().paused and pause.visible and pause.get_node("VBox/Title").text == "暂停"
		and not SceneManager.is_transitioning() and SaveSystem._retry.is_stopped(),
		"an early write clears the stale warning and leaves the menu open")
	GameManager.gold = gold
	SaveSystem.save_room_progress_only()
	_expect(recoveries.size() == 1, "report the recovery once, not on ordinary writes")
	SaveSystem.save_recovered.disconnect(recovered)


func _check_extra_records() -> void:
	var old := {"current_scene": PEAK, "discovered_rooms": {PEAK: {"pilgrimage_ridge":true}}}
	SaveSystem.apply_progress(old, true)
	_expect(GameManager.chart_shows(PEAK, "pilgrimage_ridge", Vector2.ZERO),
			"a pre-survey save keeps the discovered room")
	for damaged in [[], false, null, "missing"]:
		old.charted_tracks = damaged
		old.atlas_goal = "SnowyPeak"
		old.atlas_room = "pilgrimage_ridge"
		SaveSystem.apply_progress(old, true)
		_expect(GameManager.is_room_discovered(PEAK, "pilgrimage_ridge")
				and not GameManager.chart_has_room(PEAK, "pilgrimage_ridge") and GameManager.atlas_goal.is_empty(),
				"damaged survey data cannot become a full map or a signed room")
	var data := {
		"current_scene": PEAK, "story_flags":{"boss1_defeated":1, "boss2_defeated":"false"},
		"discovered_rooms":{PEAK:[], CABIN:{"home":true, "missing":[]}},
		"skills":{"parallel_skiing":true, "ice_blade":["bad"]},
		"snow_oaths":{"unlocked":[{}, "return_edge", 7], "equipped":[false, "return_edge"]},
		"pending_equipment_drops":[{"slot":0, "x":[]}, {"slot":37}, {"slot":1.5},
			{"id":"old", "slot":1.0}, {"id":"sword", "slot":4.0}]
	}
	_expect(SaveSystem._resume_route(data).scene == SaveSystem.BLIZZARD_HIGHLANDS_SCENE,
			"invalid flags do not bypass the second keeper in the slot preview")
	SaveSystem.apply_progress(data, true)
	_expect(GameManager.has_story_flag("boss1_defeated") and not GameManager.has_story_flag("boss2_defeated"),
			"resume and preview use the same locks")
	_expect(GameManager.is_room_discovered(CABIN, "home") and not GameManager.is_room_discovered(CABIN, "missing")
			and GameManager.discover_room(PEAK, "pilgrimage_ridge"), "only restore valid discoveries")
	_expect(SkillManager.has_skill(SkillManager.Skill.PARALLEL_SKIING) and
			not SkillManager.has_skill(SkillManager.Skill.ICE_BLADE), "not every truthy value is a skill")
	_expect(SnowOathManager.equipped_oaths == ["return_edge"], "valid loadout survives bad ids")
	_expect(GameManager.pending_equipment_drops.size() == 1 and GameManager.pending_equipment_drops[0].id == "old",
			"legacy goggles survive malformed neighbours")


func _check_early_peak_camp() -> void:
	# The highlands line was saved before journals and distinct keeper flags.
	var camp := {"current_scene": PEAK, "respawn_scene": PEAK, "respawn_x": 300, "respawn_y": 856,
		"evolution_count": 3, "story_flags": {"blizzard_highlands_entry_quote": true},
		"skills": {"parallel_skiing": true, "back_flip": true, "carving": true}, "gold": 28}
	var third := SaveSystem.BOSS3_DEFEATED_FLAG
	_expect(SaveSystem._resume_route(camp).scene == PEAK and Achievements.survey.measure(camp)[third].x == 1,
		"pre-journal summit survives the slot preview and medal survey")
	var maps := ["res://scenes/maps/TestMap.tscn", SaveSystem.GLACIER_MAZE_SCENE,
		SaveSystem.BLIZZARD_HIGHLANDS_SCENE, SaveSystem.ICE_CAVE_SCENE, PEAK]
	for location in maps:
		for fire in maps:
			var travelling := camp.duplicate(true)
			travelling.current_scene = location
			travelling.respawn_scene = fire
			_expect(SaveSystem._resume_route(travelling).scene == fire
					and third in SaveSystem.legacy_keeper_flags(travelling),
					"old pause exit keeps the actual camp and the vanquished keeper")
	for field in ["current_scene", "respawn_scene"]:
		for place in ["", VILLAGE, "res://scenes/maps/MoonTraverse.tscn", "res://scenes/maps/NorthTraverse.tscn"]:
			var unknown := camp.duplicate(true)
			unknown[field] = place
			_expect(third not in SaveSystem.legacy_keeper_flags(unknown), "not a pre-journal map " + place)
	for key in ["story_log", "discovered_rooms", "snow_oaths", "growth_version",
				"charted_tracks", "sighted_places", "atlas_goal", "atlas_room"]:
		var newer := camp.duplicate(true)
		newer[key] = 2 if key == "growth_version" else {}
		_expect(SaveSystem._resume_route(newer).scene == SaveSystem.ICE_CAVE_SCENE, "no modern bypass with " + key)
	for flags in [null, [], {}, {"blizzard_highlands_entry_quote": true, "boss3_defeated": false}]:
		var ambiguous := camp.duplicate(true)
		ambiguous.story_flags = flags
		_expect(SaveSystem._resume_route(ambiguous).scene == SaveSystem.ICE_CAVE_SCENE, "ambiguous third lock")
	SaveSystem.select_slot(5)
	SaveSystem._write_slot(camp)
	SaveSystem.save_room_progress_only()
	var partial := SaveSystem.read_slot(5)
	_expect(partial.gold == 28 and partial.story_flags.size() == 2 and partial.story_flags.get(third, false)
		and SaveSystem._resume_route(partial).scene == PEAK, "mapping before a full save preserves just the earned lock")
	var lamp := preload("res://scripts/patrol/LanternFlight.gd").LAKE
	var previous := GameManager.story_flags.duplicate(true)
	GameManager.set_story_flag(lamp)
	GameManager.set_story_flag(third)
	for scheme in ["early", "unmarked", "modern"]:
		for camera in [false, true]:
			var stored := camp.duplicate(true)
			if scheme == "unmarked":
				stored.erase("story_flags")
			elif scheme == "modern":
				stored.growth_version = 2
			var route := SaveSystem._resume_route(stored)
			_expect(SaveSystem._write_slot(stored), "stage a pre-journal switch")
			if camera:
				SaveSystem.save_ridge_album()
			else:
				SaveSystem.save_trail_mark(lamp)
			partial = SaveSystem.read_slot(5)
			_expect(partial.gold == camp.gold and SaveSystem._resume_route(partial) == route
					and partial.story_flags.get(third, false) == (scheme != "modern")
					and partial.story_flags.get(lamp, false) == (not camera),
					scheme + " partial switch preserves only the earned victory")
	GameManager.story_flags = previous


func _check_slot_art(menu) -> void:
	const Journey := preload("res://scripts/systems/MountainJourney.gd")
	var checkpoint := {"current_scene": PEAK, "respawn_scene": "res://scenes/maps/NorthTraverse.tscn"}
	for stage in [0, 1, 2]:
		checkpoint.evolution_count = stage
		_expect(SaveSystem._write_slot(checkpoint), "stage a cross-region return")
		var before := FileAccess.get_sha256(SaveSystem.SAVE_PATH)
		SaveSystem.select_slot(1)
		menu._preview_slot(5)
		var area: String = ["GlacierMaze", "BlizzardHighlands", "NorthTraverse"][stage]
		var view: String = ["GlacierMaze", "BlizzardHighlands", "IceCave"][stage]
		_expect(menu._place.text.begins_with(GameManager.AREA_NAMES[area]) and menu._plate.visible
			and menu._plate.texture.resource_path.get_file() == Journey.VIEWS[view], "camp artwork for " + area)
		_expect(SaveSystem.active_slot == 1 and FileAccess.get_sha256(SaveSystem.slot_path(5)) == before,
			"browsing another slot changes neither selection nor progress")
		SaveSystem.select_slot(5)


func _check_return_locks() -> void:
	const NORTH := "res://scenes/maps/NorthTraverse.tscn"
	SaveSystem.select_slot(5)
	var data := {"current_scene": PEAK, "respawn_scene": NORTH, "respawn_x": 410, "respawn_y": 115}
	_expect(SaveSystem._resume_route(data).scene == SaveSystem.GLACIER_MAZE_SCENE, "resolve successive missing locks")
	data.evolution_count = 2
	_expect(SaveSystem._resume_route(data).scene == NORTH, "legacy second keeper opens the north saddle")
	data.evolution_count = 1
	SaveSystem._write_slot(data)
	_expect(SaveSystem.slot_label(5).begins_with("折风高脊"), "slot previews the accessible camp")
	if not SaveSystem.load_save():
		_expect(false, "recover a checkpoint behind a closed saddle")
		return
	await SceneManager.scene_transition_finished
	if not _at(SaveSystem.BLIZZARD_HIGHLANDS_SCENE): return
	_expect(GameManager.respawn_scene == SaveSystem.BLIZZARD_HIGHLANDS_SCENE and GameManager.respawn_position != Vector2(410,115),
			"do not retain the inaccessible north checkpoint")
	get_tree().current_scene.get_node("Player").respawn()
	await SceneManager.scene_transition_finished
	_expect(get_tree().current_scene.scene_file_path == SaveSystem.BLIZZARD_HIGHLANDS_SCENE, "respawn still respects the saddle lock")

func _check_departure_kit() -> void:
	const Lens := EquipmentManager.Slot.GOGGLES
	_expect(EquipmentManager.worn_slots() == [EquipmentManager.Slot.SNOWBOARD, Lens] and
		EquipmentManager.equipment_level[Lens] == 1 and EquipmentManager.unlocked_level[Lens] == 1,
		"start in the cabin wearing the mentor's goggles and the starter skis")
	_expect(is_equal_approx(EquipmentManager.attack_range_bonus(), 0.10) and
		is_equal_approx(EquipmentManager.attack_damage_bonus(), 0.10) and not EquipmentManager.has_lighting(),
		"only the base lens takes effect before the first letter")
	_expect(not StoryLogManager.is_read("mentor_departure_warning") and NotificationManager.last_entry.is_empty()
		and not NotificationManager.is_busy(), "departure needs neither a letter nor a pickup toast")


func _check_pickup_saves(player: Node) -> void:
	var skill := preload("res://scenes/systems/SkillPickup.tscn").instantiate()
	add_child(skill)
	skill._on_body_entered(player)
	_expect(SaveSystem._read_slot().skills.ice_blade, "ice blade saved before the pickup fades")
	var helmet := preload("res://scenes/systems/EquipmentPickup.tscn").instantiate()
	helmet.slot = EquipmentManager.Slot.HELMET
	add_child(helmet)
	helmet._try_collect(player)
	var slot := SaveSystem._read_slot()
	_expect(slot.equipment.helmet == 1 and slot.equipment_progress.helmet == 1, "a new pickup is banked before leaving")
	_expect(slot.equipment.goggles == 1 and slot.equipment_progress.goggles == 1, "the first save retains the gift")


func _check_interruption() -> void:
	var path := SaveSystem.SAVE_PATH
	var pending := path + ".pending"
	var original := FileAccess.get_file_as_bytes(path)
	# A temporary directory at the staging location forces an open failure.
	_expect(DirAccess.make_dir_absolute(pending) == OK, "simulate a blocked write")
	_expect(SaveSystem._replace_slot(original) != OK, "surface failed writes")
	_expect(DirAccess.remove_absolute(pending) == OK, "remove simulated blockage")
	var interrupted := FileAccess.open(pending, FileAccess.WRITE)
	interrupted.store_buffer(original.slice(0, original.size() >> 1))
	interrupted.close()
	_expect(FileAccess.get_file_as_bytes(path) == original, "the previous save must survive interruption")
	_expect(SaveSystem._read_slot().get("gold") == GameManager.gold, "never read the partial copy")


func _at(path: String) -> bool:
	var scene := get_tree().current_scene
	if scene != null and scene.scene_file_path == path:
		return true
	push_error("Expected %s; reached %s" % [path, scene.scene_file_path if scene else "<none>"])
	for issue in failures:
		push_error(issue)
	get_tree().quit(1)
	return false
