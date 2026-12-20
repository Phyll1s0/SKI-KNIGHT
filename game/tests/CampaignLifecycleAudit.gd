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
	var menu = load(MENU).instantiate()
	get_tree().root.add_child(menu)
	get_tree().current_scene = menu
	await _frames(70)
	_expect(get_window().title == menu.get_node("Subtitle").text, "window title matches the menu")
	_expect(menu.start_btn.has_focus() and not menu.continue_btn.visible, "new player starts on New Game")
	menu.get_node("MainButtons/SlotBtn").pressed.emit()
	_expect(menu.get_node("Slots").visible and menu.get_node("Slots").get_child_count()==6,"five save slots and a back command")
	menu.get_node("Slots").get_child(4).pressed.emit()
	_expect(SaveSystem.active_slot==5 and not menu.continue_btn.visible,"selecting an empty slot leaves Continue unavailable")
	GameManager.gold = 23
	for bad in [{}, {"gold": 78}, {"current_scene": CABIN, "equipment": []}, {"current_scene": "res://scenes/maps/Removed.tscn"}]:
		var bytes := JSON.stringify(bad).to_utf8_buffer()
		_expect(SaveSystem._replace_slot(bytes) == OK, "write malformed fixture")
		_expect(SaveSystem.slot_label(5) == "无法读取", "invalid slot is not a journey")
		menu._refresh_save_ui()
		menu.continue_btn.pressed.emit()
		_expect(GameManager.gold == 23 and not SceneManager.is_transitioning(), "reject a bad journey before changing live state")
		_expect(FileAccess.get_file_as_bytes(SaveSystem.SAVE_PATH) == bytes, "failed continue preserves the file")
		if SceneManager.is_transitioning(): break
	SaveSystem.delete_save()
	menu._open_slots()
	menu.get_node("Slots").get_child(0).pressed.emit()
	var controls = menu.get_node("GamepadSettings")
	controls.open_panel()
	await _frames(4)
	_expect(not get_tree().paused and controls.visible, "the gamepad guide does not freeze the main menu")
	controls.close_panel()
	var prelude := SoundManager._music
	menu.start_btn.pressed.emit()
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
	_expect(DirAccess.remove_absolute(pending) == OK, "allow retry")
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
	SaveSystem.select_slot(1)
	_expect(menu.continue_btn.has_focus() and not saved.is_empty(), "saved game defaults to Continue")
	menu.start_btn.pressed.emit()
	_expect(menu.get_node("Overwrite/Keep").has_focus(), "overwrite defaults to Keep")
	menu.get_node("Overwrite/Keep").pressed.emit()
	_expect(saved == FileAccess.get_file_as_bytes(SaveSystem.SAVE_PATH), "cancel preserves save bytes")
	menu.continue_btn.pressed.emit()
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
	peak.get_node("Player").travel_rescue_passage(peak.get_node("PortalExit").position)
	for frame in 60:
		if get_tree().has_group("victory_sequence"):
			break
		await _frames(1)
	_expect(get_tree().has_group("victory_sequence") and not get_tree().paused, "the victory lead-in runs before pause")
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
	overlay.get_node("VBox/MenuBtn").pressed.emit()
	await _frames(90)
	if not _at(MENU): return
	get_tree().current_scene.get_node("MainButtons/ContinueBtn").pressed.emit()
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
	menu.get_node("Overwrite/Replace").pressed.emit()
	await _frames(49)
	if not _at(INTRO): return
	var skip := InputEventAction.new()
	skip.action = "ui_cancel"
	skip.pressed = true
	get_viewport().push_input(skip)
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
	await _check_return_locks()
	SoundManager._release_all_audio_for_shutdown()
	await _frames(180)
	for issue in failures:
		push_error(issue)
	if failures.is_empty(): print("CAMPAIGN_LIFECYCLE_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))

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
