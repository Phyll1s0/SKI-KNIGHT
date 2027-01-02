extends "res://tests/SkiTraversalAudit.gd"

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	await _options()
	await _tower()
	PlaytestTelemetry.start_new_save_session()
	for chapter in ["GlacierMaze","BlizzardHighlands","IceCave","SnowyPeak"]:
		await _retry(chapter)
	await _choir()
	PlaytestTelemetry.discard_session()
	await _continue_wind_trial()
	await _old_lessons()
	await _lost_camp()
	await _buried_berth()
	await _pass_injury()
	await _leave_during_fade()
	SoundManager._release_all_audio_for_shutdown()
	for issue in failures: push_error(issue)
	if failures.is_empty(): print("TRAIL_RETRY_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)

func _continue_wind_trial() -> void:
	const Patrol := preload("res://scripts/patrol/PatrolLinks.gd")
	var camp := Patrol.return_position("BlizzardHighlands")
	GameManager.respawn_scene = SaveSystem.BLIZZARD_HIGHLANDS_SCENE
	GameManager.respawn_position = camp
	GameManager.evolution_count = 1
	GameManager.story_flags = {"boss1_defeated":true, "wind_abbey_passed":true}
	_expect(not SaveSystem._resume_wind_trial(), "the abbey alone cannot skip the flags")
	GameManager.set_story_flag("rescue_flag_run_crossed")
	GameManager.set_story_flag("wind_abbey_passed",false)
	_expect(not SaveSystem._resume_wind_trial(), "a crossing alone does not bypass the abbey")
	GameManager.set_story_flag("wind_abbey_passed")
	GameManager.respawn_position = Vector2(3000,260)
	_expect(not SaveSystem._resume_wind_trial(), "leave a chosen shelter alone")
	GameManager.respawn_position = camp
	GameManager.set_story_flag("boss2_defeated")
	_expect(not SaveSystem._resume_wind_trial(), "no forced return to a cleared chapel")
	GameManager.set_story_flag("boss2_defeated",false)
	var data := SaveSystem.capture_progress()
	data.current_scene = GameManager.respawn_scene
	SaveSystem._write_slot(data)
	var holder := Node.new()
	get_tree().root.add_child(holder)
	get_tree().current_scene = holder
	if not SaveSystem.load_save():
		_expect(false, "read the wind crossing save")
		get_tree().current_scene = self
		holder.free()
		return
	await SceneManager.scene_transition_finished
	await _frames(18)
	var map = get_tree().current_scene
	_expect(InteractionFocus.focused == map.get_node("CourtMouth") and not map.can_retry_court(),
			"continue outside the earned chapel, not in combat")
	_expect(GameManager.respawn_position == camp and not GameManager.has_story_flag("boss2_intro_seen"),
			"keep the camp and let the rider start the encounter")
	_press_interact()
	await _frames(62)
	_expect(map.can_retry_court(), "the chapel still opens by hand after continuing")
	get_tree().current_scene = self
	map.free()
	await _frames(5)

func _old_lessons() -> void:
	const EARLY := SaveSystem.BLIZZARD_HIGHLANDS_SCENE
	const CAVE := SaveSystem.ICE_CAVE_SCENE
	const PEAK := SaveSystem.SNOWY_PEAK_SCENE
	var original := SaveSystem.capture_progress().duplicate(true)
	var previous_slot := SaveSystem.active_slot
	SaveSystem.select_slot(5)
	var holder := Node.new()
	get_tree().root.add_child(holder)
	get_tree().current_scene = holder
	for stage in [1, 2, 3]:
		var scene: String = [EARLY, CAVE, PEAK][stage - 1]
		var old := {"current_scene":scene, "respawn_scene":scene, "gold":37, "evolution_count":stage}
		if stage == 2:
			old.has_double_jump = true
		_expect(SaveSystem._write_slot(old), "stage a pre-skill checkpoint")
		var before := FileAccess.get_sha256(SaveSystem.SAVE_PATH)
		_expect(Achievements.survey.measure(old).skills.x == stage and not old.has("skills")
				and FileAccess.get_sha256(SaveSystem.SAVE_PATH) == before, "the preview does not repair a save")
		if not SaveSystem.load_save():
			_expect(false, "load the old checkpoint")
			break
		await SceneManager.scene_transition_finished
		await _frames(24)
		var map := get_tree().current_scene
		var skier := SceneManager.current_rider()
		_expect(map.scene_file_path == scene and GameManager.evolution_count == stage
				and GameManager.gold == 37 and not GameManager.has_ice_blade, "recover only the earned moves")
		if stage == 2:
			Input.action_press("jump")
			await _frames(10)
			Input.action_release("jump")
			await _frames(14)
			Input.action_press("jump")
			await _frames(3)
			Input.action_release("jump")
			_expect(skier._double_jump_used and skier.velocity.y < -300 and GameManager.has_double_jump,
					"a second real jump after the second lock")
			_expect(not map.get_node("ChainMemoryCarvingGate").is_gate_open(), "the third turn still needs its keeper")
		else:
			var gate = map.get_node("ParallelSkiGate" if stage == 1 else "CarvingGate")
			Input.action_press("move_right")
			await _frames(195)
			Input.action_release("move_right")
			_expect(gate.is_gate_open() and skier.global_position.x > gate.global_position.x + 128,
					"cross the original gate on skis after Continue")
	var last := get_tree().current_scene
	get_tree().current_scene = self
	last.free()
	await _frames(3)
	var won := {"current_scene":CAVE, "story_flags":{"boss1_defeated":1, "boss2_defeated":true},
			"player_level":7, "growth_version":2, "skills":{"parallel_skiing":true}}
	SaveSystem.apply_progress(won, true)
	_expect(GameManager.evolution_count == 2 and GameManager.player_level == 7 and SkillManager.can_double_jump(),
			"the next lesson follows the two proven victories even without an old count")
	GameManager.set_story_flag("boss3_defeated")
	GameManager.evolve()
	_expect(SkillManager.carving_all_surface_brake(), "the giant teaches the third turn")
	var uncertain := {"current_scene":PEAK, "growth_version":2, "evolution_count":3, "player_level":9}
	SaveSystem.apply_progress(uncertain, true)
	_expect(SaveSystem._resume_route(uncertain).scene == CAVE and not SkillManager.carving_all_surface_brake()
			and GameManager.player_level == 9, "an ambiguous third lock preserves levels but grants no pass")
	GameManager.set_story_flag("boss3_defeated")
	GameManager.evolve()
	_expect(SkillManager.carving_all_surface_brake(), "a real victory still teaches carving at the cap")
	for count in [1.5, 4, -1]:
		var damaged := {"current_scene":PEAK, "evolution_count":count}
		_expect(SaveSystem.legacy_keeper_flags(damaged).is_empty(), "an invalid count is not a win")
	SaveSystem.apply_progress({"current_scene":EARLY, "has_double_jump":true}, true)
	_expect(SkillManager.can_double_jump() and not GameManager.has_story_flag("boss2_defeated"),
			"the old jump bit alone never proves a keeper victory")
	SaveSystem.apply_progress({"current_scene":EARLY}, true)
	_expect(not SkillManager.can_double_jump() and not GameManager.has_double_jump, "no lesson leaks into another rider")
	SaveSystem.select_slot(previous_slot)
	SaveSystem.apply_progress(original)

func _lost_camp() -> void:
	const ROAD := "res://scenes/maps/TestMap.tscn"
	var other_slot := SaveSystem.active_slot
	var other_hash := FileAccess.get_sha256(SaveSystem.SAVE_PATH)
	SaveSystem.select_slot(4)
	var data := {"current_scene": ROAD, "respawn_scene": ROAD, "respawn_x": 400, "respawn_y": 1230,
		"gold": 67, "player_hp": 11, "story_flags": {"village_departure":true}, "charted_tracks": {}}
	_expect(SaveSystem._write_slot(data), "stage a camp under the snow")
	var holder := Node.new()
	get_tree().root.add_child(holder)
	get_tree().current_scene = holder
	var old_camps := {
		"void": Vector2(436, -33752), "buried": Vector2(400, 816),
		"bridge": Vector2(7705, 661), "retired": Vector2(2630, 656), "valid": Vector2(400, 656)}
	for visit in ["lost", "reopen", "void", "buried", "settled", "bridge", "retired", "valid"]:
		if old_camps.has(visit):
			data.respawn_x = old_camps[visit].x
			data.respawn_y = old_camps[visit].y
			_expect(SaveSystem._write_slot(data), "stage the " + visit + " checkpoint")
		if not SaveSystem.load_save():
			_expect(false, "load the road " + visit)
			break
		await SceneManager.scene_transition_finished
		await _frames(45)
		var skier := SceneManager.current_rider()
		var saved := SaveSystem.read_slot(4)
		if not is_instance_valid(skier) or not skier.is_on_floor() or GameManager.death_retry_pending:
			_expect(false, visit + " fell on arrival")
			break
		_expect(saved.gold == 67 and saved.player_hp == 11 and saved.story_flags.village_departure,
			visit + " keeps the journey without saving the automatic heal")
		if visit in ["lost", "reopen", "void"]:
			_expect(absf(skier.global_position.x - 200) < 5 and saved.respawn_x == 0 and saved.respawn_y == 0,
				"land at the same region entrance, including on the next launch")
		elif visit in ["buried", "settled"]:
			_expect(skier.global_position.distance_to(Vector2(400, 656)) < 3
				and saved.respawn_x == 400 and absf(saved.respawn_y - 656) <= 5,
				"move an embedded skier back to the same camp on both launches")
		elif visit == "bridge":
			_expect(skier.global_position.distance_to(Vector2(7705, 662)) < 4 and saved.respawn_x == 7705,
				"the post returns under a passable bridge, not inside a snow bank")
		elif visit == "retired":
			_expect(absf(skier.global_position.x - 3720) < 5 and saved.respawn_x == 3720,
				"an old camp still moves to the nearest surviving shelter")
		else:
			_expect(absf(skier.global_position.x - 400) < 5, "honor a camp with solid ground")
			skier.global_position.y = get_tree().current_scene.pit_death_y + 1
			await _frames(3)
			_expect(GameManager.death_retry_pending and GameManager.respawn_position.x == 400,
				"a later fall still costs a life and keeps the real camp")
			if not GameManager.death_retry_pending:
				break
			await SceneManager.scene_transition_finished
			await _frames(12)
			skier = SceneManager.current_rider()
			_expect(is_instance_valid(skier) and skier.is_on_floor() and absf(skier.global_position.x - 400) < 5,
				"revive at the working camp")
			_expect(get_tree().current_scene.get_node("SavePoint1").rest_and_save()
				and SaveSystem.read_slot(4).player_hp == GameManager.player_max_hp, "deliberate rest saves the heal")
	_expect(FileAccess.get_sha256(SaveSystem.slot_path(other_slot)) == other_hash, "protect the other journey")
	var map := get_tree().current_scene
	get_tree().current_scene = self
	map.free()
	SaveSystem.select_slot(other_slot)
	await _frames(5)


func _buried_berth() -> void:
	const Land := preload("res://scripts/patrol/Relief.gd")
	const ABBEY := "res://scenes/maps/WindAbbey.tscn"
	var other_slot := SaveSystem.active_slot
	var previous := SaveSystem.capture_progress().duplicate(true)
	SaveSystem.select_slot(4)
	var book := preload("res://scripts/patrol/AbbeyBook.gd").new()
	var room: Dictionary = book.routes.window_return
	var floor_at: Vector2 = room.origin + Land.foot(room.ground, 10950)
	var bridge: Vector2 = room.origin + Land.foot(room.sections[2].bridge, 10125)
	var data := {"current_scene": ABBEY, "respawn_scene": ABBEY, "gold": 67, "player_hp": 13,
		"story_flags": {"boss1_defeated": true, "winter_patrol": true}, "charted_tracks": {}}
	var holder := Node.new()
	get_tree().root.add_child(holder)
	get_tree().current_scene = holder
	for stop in ["buried", "reopen", "lost_roof", "bridge"]:
		var surface := bridge if stop == "bridge" else floor_at
		if stop == "lost_roof":
			# West of the layered shutters, there is no intermediate rail.
			surface = room.origin + Land.foot(room.ground, 4600)
		if stop != "reopen":
			data.respawn_x = surface.x
			data.respawn_y = surface.y + {"buried": 70, "lost_roof": -498}.get(stop, -26)
			_expect(SaveSystem._write_slot(data), "write " + stop + " berth")
		if not SaveSystem.load_save():
			_expect(false, "continue at " + stop + " berth")
			break
		await SceneManager.scene_transition_finished
		await _frames(26)
		var skier := SceneManager.current_rider()
		var saved := SaveSystem.read_slot(4)
		var boots := skier.global_position + Vector2.DOWN * 24
		_expect(GameManager.current_room_id == room.id and skier.is_on_floor() and boots.distance_to(surface) < 5,
			stop + " must land on the intended stratum, never inside bedrock")
		_expect(saved.gold == 67 and saved.player_hp == 13 and saved.story_flags.boss1_defeated and saved.respawn_scene == ABBEY
			and absf(saved.respawn_x - surface.x) < 5 and absf(saved.respawn_y + 24 - surface.y) < 5,
			stop + " must keep a supported berth on disk")
	await _regraded_berths()
	var map := get_tree().current_scene
	get_tree().current_scene = self
	map.free()
	SaveSystem.select_slot(other_slot)
	SaveSystem.apply_progress(previous)
	await _frames(5)


# Both cuts had already been shortened when these camps were written.
# Keep their x even if the new approach is above or below the old snow.
func _regraded_berths() -> void:
	const Land := preload("res://scripts/patrol/Relief.gd")
	const WORKS := "res://scenes/maps/RimeWorks.tscn"
	var book := preload("res://scripts/patrol/RimeBook.gd").new()
	for example in [["press_gate", 1745, 1083], ["tube_neck", 2610, 777]]:
		var room: Dictionary = book.routes[example[0]]
		var old: Vector2 = room.origin + Vector2(example[1], example[2])
		var surface: Vector2 = room.origin + Land.foot(room.ground, old.x)
		var kit := book.settle_position(old + Vector2.UP * 42)
		_expect(absf(kit.x - old.x) < 1 and absf(kit.y + 30 - surface.y) < 1,
			room.id + " keep lost gear by the same bend")
		var data := {"current_scene": WORKS, "respawn_scene": WORKS, "gold": 67,
			"respawn_x": old.x, "respawn_y": old.y - 24, "story_flags": {"boss1_defeated": true},
			"charted_tracks": {}}
		_expect(SaveSystem._write_slot(data), room.id + " previous approach")
		for visit in 2:
			if not SaveSystem.load_save():
				_expect(false, room.id + " resume after reshaping the bank")
				return
			await SceneManager.scene_transition_finished
			await _frames(55)
			var skier := SceneManager.current_rider()
			var saved := SaveSystem.read_slot(4)
			var stored := Vector2(saved.respawn_x, saved.respawn_y)
			var boots := skier.global_position + Vector2.DOWN * 24
			_expect(GameManager.current_room_id == room.id and skier.is_on_floor()
				and boots.distance_to(surface) < 4 and stored.distance_to(skier.global_position) < 2
				and saved.gold == 67, "%s load %d stays put through the fade" % [room.id, visit])
		Input.action_press("move_right")
		await _frames(15)
		Input.action_release("move_right")
		_expect(SceneManager.current_rider().global_position.x > old.x + 6, room.id + " push off after continue")


# The same ice hit can resolve on either side of a portal collision.
# Death owns the retry or the gate owns the crossing, never both.
func _pass_injury() -> void:
	var other_slot := SaveSystem.active_slot
	SaveSystem.select_slot(5)
	var glacier = load(SaveSystem.GLACIER_MAZE_SCENE).instantiate()
	get_tree().root.add_child(glacier)
	get_tree().current_scene = glacier
	var skier = glacier.get_node("Player")
	skier.travel_rescue_passage(Vector2(250,810))
	await _frames(35)
	skier.travel_rescue_passage(Vector2(45,855))
	skier.take_damage(9999, Vector2(71,855))
	await _frames(6)
	_expect(GameManager.death_retry_pending and not SceneManager.is_transitioning(), "a fatal hit blocks the doorway")
	var chart := get_tree().get_first_node_in_group("full_map_ui")
	var pause = glacier._get_pause_menu()
	for action in ["open_map", "ui_cancel"]:
		for down in [true, false]:
			var event := InputEventAction.new()
			event.action = action
			event.pressed = down
			get_viewport().push_input(event)
		await _frames(2)
		_expect(not chart.is_open() and not pause.visible and not get_tree().paused,
			"a dying skier cannot stop the retry with " + action)
		if chart.is_open():
			chart.close_map()
		if pause.visible:
			pause.close_menu()
	if GameManager.death_retry_pending or SceneManager.is_transitioning():
		await SceneManager.scene_transition_finished
		await _frames(12)
	skier = SceneManager.current_rider()
	if skier and skier.get_parent().name == "GlacierMaze":
		_expect(skier.hp == skier.max_hp and absf(skier.position.x - 250) < 5, "revive inside the glacier")
		_menu_key(KEY_ESCAPE)
		pause = get_tree().current_scene._get_pause_menu()
		_expect(pause.visible and get_tree().paused, "pause works again after the retry")
		pause.close_menu()
		GameManager.take_damage(GameManager.player_hp - 1)
		await _cross_west(skier, "TestMap", true)
		skier = SceneManager.current_rider()
		if skier and skier.get_parent().name == "TestMap":
			_expect(skier.hp == 1 and GameManager.player_hp == 1, "a late shot cannot send a dead rider through")
			skier.travel_rescue_passage(Vector2(-313,656))
			await _cross_west(skier, "EndingVillage", false)
			skier = SceneManager.current_rider()
			_expect(skier and skier.hp == skier.max_hp and GameManager.player_hp == skier.hp
				and is_equal_approx(skier.get_parent().get_node("HUD")._health, 1.0), "the village heals both rider and gauge")
	else:
		_expect(false, "the retry went to the wrong region")
	var map := get_tree().current_scene
	get_tree().current_scene = self
	map.free()
	SaveSystem.select_slot(other_slot)
	await _frames(5)


func _use_both_blades() -> void:
	var unlocked := GameManager.has_ice_blade
	GameManager.has_ice_blade = true
	Input.action_press("attack")
	Input.action_press("skill")
	await _frames(2)
	Input.action_release("attack")
	Input.action_release("skill")
	GameManager.has_ice_blade = unlocked


func _cross_west(skier, region: String, fire: bool) -> void:
	Input.action_press("move_left")
	for tick in 135:
		if SceneManager.is_transitioning(): break
		await _frames(1)
	Input.action_release("move_left")
	if not SceneManager.is_transitioning():
		_expect(false, "reach the gate to " + region)
		return
	if fire:
		var shot = preload("res://scenes/enemies/IceBall.tscn").instantiate()
		skier.get_parent().add_child(shot)
		shot.global_position = skier.global_position + Vector2(55,0)
		shot.speed = 920
		shot.init(Vector2.LEFT)
		# A patrol can reach an open gate while the old world is fading.
		var guard := preload("res://scenes/enemies/IceTurret.tscn").instantiate()
		guard.position = skier.position + Vector2(95, 0)
		skier.get_parent().add_child(guard)
		guard.set_physics_process(false)
		var guard_hp: int = guard.hp
		var helmet := EquipmentManager.Slot.HELMET
		var worn: int = EquipmentManager.equipment_level.get(helmet, 0)
		var unlocked: int = EquipmentManager.unlocked_level.get(helmet, 0)
		EquipmentManager.equip(helmet)
		skier.velocity.x = 520
		await _use_both_blades()
		_expect(not skier._is_attacking and skier._skill_timer <= 0.0,
				"the departing skier cannot swing or launch another blade through a closing gate")
		await _frames(7)
		_expect(absf(skier.position.x - guard.position.x) <= skier.helmet_collision_forward_range,
				"the helmet reached the guard")
		_expect(guard.hp == guard_hp, "the departing helmet struck the guard for " + str(guard_hp - guard.hp))
		EquipmentManager.unlocked_level[helmet] = unlocked
		EquipmentManager.equip(helmet, worn)
		_expect(not is_instance_valid(shot) and not skier._is_dead and skier.hp == 1,
			"the projectile reached the departing rider during the fade")
	await SceneManager.scene_transition_finished
	if fire:
		var arrived := SceneManager.current_rider()
		await _use_both_blades()
		_expect(arrived._is_attacking and arrived._skill_timer > 0.0, "both attacks work on arrival")
	await _frames(12)
	_expect(get_tree().current_scene.name == region and not GameManager.death_retry_pending, "arrive in " + region)


func _leave_during_fade() -> void:
	var rider = preload("res://scenes/player/Player.tscn").instantiate()
	var ice = preload("res://scenes/systems/BreakableIcePlatform.tscn").instantiate()
	add_child(rider)
	add_child(ice)
	rider.set_physics_process(false)
	ice._crack()
	rider.die()
	await _frames(5)
	_expect(ice._breaking and rider._is_dead, "interrupt both effects before completion")
	rider.queue_free()
	ice.queue_free()
	GameManager.clear_death_retry_state()
	await _frames(70)
	_expect(get_tree().current_scene == self, "a discarded rider cannot reload the room")

func _check_options_spread(controls) -> void:
	var ink := preload("res://scripts/ui/SummitUI.gd")
	var inside: Rect2 = controls.page.get_global_rect().grow(-16)
	_expect(get_viewport().get_visible_rect().encloses(controls.page.get_global_rect()), "whole settings spread fits the viewport")
	var headings := ["显示", "声音", "操控", "辅助"]
	var rows := [["全屏","飘雪","房间名"], ["music","effects","combat"], ["按键设置","手柄与摇杆"],
			["刹车不触发冲刺","延长蓄势时间","按键提示"]]
	if OS.has_feature("web"): rows[0].erase("全屏")
	_menu_key(KEY_LEFT)
	for i in headings.size():
		if i: _menu_key(KEY_DOWN)
		var tab := get_viewport().gui_get_focus_owner() as Button
		_expect(tab and tab.text == headings[i] and controls.heading.text == headings[i], "current category " + headings[i])
		var left: Array = []
		var right: Array = []
		var titles: Array = []
		for item in controls.page.get_children():
			if not item.is_visible_in_tree(): continue
			if item is Label:
				titles.append(item.text)
				_expect(item.get_theme_font("font") == ink.BRUSH_FACE and item.get_theme_font_size("font_size") >= 40,
						"large settings heading " + item.text)
			if item is Button and item.text in headings: left.append(item.text)
			elif item is Button and item.text != "返回": right.append(item.text)
			elif item is HSlider: right.append(str(item.name))
			for text in [item] + item.get_children():
				if not (text is Label or text is Button): continue
				var expected_face: Font = ink.BRUSH_FACE if text == item and item is Label else ink.PRINT_FACE
				_expect(inside.encloses(text.get_global_rect()) and text.get_theme_font("font") == expected_face
						and text.get_theme_font_size("font_size") >= 28, "readable settings text " + text.text)
		_expect(titles == ["设置", headings[i]] and left == headings, "all four categories and one current heading")
		_expect(right == rows[i] and right.size() <= 3, "only the current options are shown for " + headings[i])
	_menu_pad(JOY_BUTTON_A)
	var brake: Button = controls.page.get_node("steady_brake")
	_expect(brake.has_focus(), "confirm moves from the category to its first switch")
	var previous := brake.button_pressed
	_menu_pad(JOY_BUTTON_A)
	_expect(TrailOptions.values.steady_brake != previous, "controller changes the brake assist")
	_menu_pad(JOY_BUTTON_A)
	_expect(TrailOptions.values.steady_brake == previous, "controller restores the brake assist")
	_menu_pad(JOY_BUTTON_LEFT_SHOULDER)
	_menu_key(KEY_PAGEUP)
	_expect(controls.page.get_node("music").has_focus(), "shoulder and Page Up return to sound")
	_menu_key(KEY_UP)
	_expect(controls._tabs[1].has_focus(), "up exits the volume slider")
	_menu_key(KEY_RIGHT)
	_expect(controls.page.get_node("music").has_focus(), "right enters the sound page")

func _options() -> void:
	var menu = load("res://scenes/ui/PauseMenu.tscn").instantiate()
	add_child(menu)
	menu.open_menu()
	menu._show_controls(true)
	await _frames(2)
	var controls = menu.get_node("Controls")
	_expect(controls.first.has_focus(),"pause options have initial focus")
	_check_options_spread(controls)
	var legacy := ConfigFile.new()
	legacy.set_value("options","effects",0)
	_expect(TrailOptions._preferences(legacy).combat == 0.0, "old silent profiles stay silent")
	legacy.set_value("options","effects",36.0)
	_expect(TrailOptions._preferences(legacy).combat == 18.0, "preserve quiet audio on migration")
	legacy.set_value("options","combat",12.0)
	_expect(TrailOptions._preferences(legacy).combat == 12.0, "never halve a saved combat level twice")
	var combat: HSlider = controls.page.get_node("combat")
	var ambience: HSlider = controls.page.get_node("effects")
	var initial_combat := combat.value
	for channel in ["PlayerJump", "Portal", "Pickup"]:
		_expect(SoundManager.get_node(channel).stream != null, channel + " has a sound")
	combat.grab_focus()
	combat.value = 32
	var rightEvent := InputEventKey.new()
	rightEvent.keycode = KEY_RIGHT
	rightEvent.pressed = true
	get_viewport().push_input(rightEvent)
	_expect(combat.value == 37, "direction rightEvent moves one five-point step")
	rightEvent.pressed = false
	get_viewport().push_input(rightEvent)
	_expect(not combat.get_global_rect().intersects(ambience.get_global_rect()), "separate attack mix row")
	combat.value = 0
	_expect(not TrailOptions._write_delay.is_stopped(), "several slider changes queue a single pending write")
	await _frames(20)
	_expect(TrailOptions._write_delay.is_stopped(), "debounce runs even in the pause menu")
	var saved := ConfigFile.new()
	_expect(saved.load(TrailOptions.FILE)==OK and saved.get_value("options","combat")==0.0,
			"combat mute persists")
	_expect(AudioServer.is_bus_mute(AudioServer.get_bus_index("Combat")) and
			not AudioServer.is_bus_mute(AudioServer.get_bus_index("Trail")), "quiet weapons, audible snow")
	combat.value = initial_combat
	_menu_pad(JOY_BUTTON_RIGHT_SHOULDER)
	var keys = menu.get_node("KeybindSettings")
	_menu_key(KEY_ENTER)
	await _frames(4)
	await _check_input_panel(keys, controls)
	await _check_capture(keys)
	await _remap(keys)
	_menu_key(KEY_ESCAPE)
	_expect(not keys.visible, "escape closes the keyboard page")
	var restored := get_viewport().gui_get_focus_owner()
	_expect(restored is Button and restored.text == "按键设置", "restore keybind focus")
	var pad = menu.get_node("GamepadSettings")
	_menu_pad(JOY_BUTTON_DPAD_DOWN)
	_menu_pad(JOY_BUTTON_A)
	await _frames(4)
	await _check_input_panel(pad, controls, true)
	var initial: float = pad.sensitivity_slider.value
	pad.sensitivity_slider.value = 0.91
	pad.sensitivity_slider.drag_ended.emit(true)
	_expect(TrailOptions._write_delay.is_stopped(), "drag release flushes without waiting")
	_expect(pad.sensitivity_slider.has_focus() and is_equal_approx(InputMap.action_get_deadzone("move_left"),0.09),"increasing sensitivity reduces dead zone")
	_expect(is_equal_approx(InputMap.action_get_deadzone("ui_up"),0.09), "menus share the stick threshold")
	_pad(JOY_BUTTON_DPAD_LEFT,true)
	_pad(JOY_BUTTON_DPAD_LEFT,false)
	_expect(is_equal_approx(pad.sensitivity_slider.value,0.86), "one pad step is five percent")
	pad.sensitivity_slider.value = initial
	_menu_pad(JOY_BUTTON_B)
	_expect(not pad.visible, "B closes the gamepad page")
	_expect(get_tree().paused and menu.get_node("Controls").is_ancestor_of(get_viewport().gui_get_focus_owner()),"return to options, still paused")
	var pad_button := get_viewport().gui_get_focus_owner() as Button
	_expect(pad_button and pad_button.text == "手柄与摇杆" and controls.heading.text == "操控", "restore the same gamepad button")
	menu.get_node("Controls").back.emit()
	_expect(menu.get_node("VBox/SettingsBtn").has_focus(),"back returns to settings")
	menu.close_menu()
	menu.free()
	var key := InputEventKey.new()
	key.physical_keycode = KEY_D
	_expect(not KeybindManager.conflict("jump",key).is_empty(),"reject occupied key")
	var old := TrailOptions.values.duplicate()
	TrailOptions.change("music",0.0)
	TrailOptions.change("steady_brake",true)
	var cfg := ConfigFile.new()
	_expect(cfg.load(TrailOptions.FILE)==OK and cfg.get_value("options","steady_brake"),"assist persists")
	_expect(AudioServer.is_bus_mute(AudioServer.get_bus_index("Score")),"score muted")
	_expect(not AudioServer.is_bus_mute(AudioServer.get_bus_index("Trail")),"effects remain audible")
	for option in ["music","steady_brake"]: TrailOptions.change(option,old[option])

func _remap(keys) -> void:
	var old := FileAccess.open(KeybindManager.SETTINGS_PATH,FileAccess.WRITE)
	old.store_string(JSON.stringify({"jump":{"kind":"joy_button","button_index":JOY_BUTTON_PADDLE1},
		"attack":{"kind":"key","keycode":KEY_H}, "skill":{"kind":"key","keycode":0},
		"ui_cancel":{"kind":"mouse_button","button_index":MOUSE_BUTTON_LEFT}}))
	old.close()
	KeybindManager._load_bindings()
	KeybindManager.apply_bindings()
	_expect(KeybindManager.get_primary_keycode("ui_cancel") == KEY_ESCAPE and KeybindManager.get_primary_keycode("skill") == KEY_K,
		"invalid cancel and key zero cannot remove keyboard defaults")
	keys._buttons.jump.pressed.emit()
	await _frames(2)
	_pad(JOY_BUTTON_B,true)
	_pad(JOY_BUTTON_B,false)
	_expect(keys._listening_action.is_empty() and keys.visible, "B cancels only capture")
	var paddle := InputEventJoypadButton.new()
	paddle.button_index = JOY_BUTTON_PADDLE1
	_expect(paddle.is_action("jump") and KeybindManager.get_primary_keycode("jump") == KEY_SPACE
		and KeybindManager.get_primary_keycode("attack") == KEY_H, "migrate legacy mixed input bindings")
	KeybindManager.reset_to_default()
	var rt := InputEventJoypadMotion.new()
	rt.axis = JOY_AXIS_TRIGGER_RIGHT
	rt.axis_value = 1.0
	_expect(rt.is_action("brake"), "RT is the spare brake")
	keys._buttons.jump.pressed.emit()
	await _frames(2)
	_pad(JOY_BUTTON_X,true)
	_pad(JOY_BUTTON_X,false)
	_expect(KeybindManager.get_gamepad_text("jump") == "手柄 X" and KeybindManager.get_gamepad_text("attack") == "手柄 A",
		"swap occupied face buttons")
	_menu_pad(JOY_BUTTON_RIGHT_SHOULDER)
	_expect(keys._buttons.attack.has_focus(), "shoulder turns the page when not capturing")
	keys._buttons.attack.pressed.emit()
	await _frames(2)
	for axis in [JOY_AXIS_LEFT_X, JOY_AXIS_TRIGGER_LEFT]:
		var motion := InputEventJoypadMotion.new()
		motion.axis = axis
		motion.axis_value = 1.0 if axis == JOY_AXIS_LEFT_X else 0.42
		get_viewport().push_input(motion)
	_expect(keys._listening_action == "attack", "ignore ordinary motion and resting fingers")
	get_viewport().push_input(rt)
	_expect(not rt.is_action("brake") and rt.is_action("attack"), "binding RT drops the spare brake")
	keys._buttons.jump.pressed.emit()
	await _frames(2)
	var lt := rt.duplicate() as InputEventJoypadMotion
	lt.axis = JOY_AXIS_TRIGGER_LEFT
	get_viewport().push_input(lt)
	KeybindManager._load_bindings()
	KeybindManager.apply_bindings()
	_expect(lt.is_action("jump") and not lt.is_action("open_pack") and rt.is_action("attack")
		and KeybindManager.get_gamepad_text("open_pack") == "手柄 X", "trigger swaps survive reload")
	_expect(KeybindManager.get_primary_keycode("jump") == KEY_SPACE and KeybindManager.get_primary_keycode("attack") == KEY_J,
		"keyboard and controller slots survive together")
	_reconnect_triggers(lt, rt)
	KeybindManager.restore_action("jump")
	_expect(KeybindManager.get_gamepad_text("jump") == "手柄 A" and not lt.is_action("jump"), "clear both slots")
	for motion in [lt,rt]:
		motion.axis_value = 0.0
		get_viewport().push_input(motion)
	KeybindManager.reset_to_default()
	await _frames(2)

func _reconnect_triggers(left: InputEventJoypadMotion, right: InputEventJoypadMotion) -> void:
	# Simulate a loss of connection while both triggers are held. No neutral
	# sample arrives for the disconnected device before its ID is reused.
	var jump := left.duplicate() as InputEventJoypadMotion
	var attack := right.duplicate() as InputEventJoypadMotion
	var other := left.duplicate() as InputEventJoypadMotion
	jump.device = 3
	attack.device = 3
	other.device = 4
	for press in [jump, attack, other]:
		KeybindManager._input(press)
		_expect(KeybindManager.fresh_press(press) and not KeybindManager.fresh_press(press.duplicate()),
			"one trigger press per device and axis")
	_expect(KeybindManager.input_device() == "gamepad", "pad prompts before disconnection")
	Input.joy_connection_changed.emit(3, false)
	if Input.get_connected_joypads().is_empty():
		_expect(KeybindManager.input_device() == "keyboard_mouse", "last pad removed restores keyboard hints")
	Input.joy_connection_changed.emit(3, true)
	var again := jump.duplicate() as InputEventJoypadMotion
	KeybindManager._input(again)
	_expect(KeybindManager.fresh_press(again) and KeybindManager.fresh_press(attack.duplicate()),
		"first LT and RT after reconnect are fresh without a release event")
	_expect(KeybindManager.input_device() == "gamepad" and again.is_action("jump") and attack.is_action("attack"),
		"returning pad keeps the trigger remap and restores its hints")
	_expect(not KeybindManager.fresh_press(other.duplicate()), "do not repeat another pad's held trigger")
	for press in [jump, attack, other]:
		press.axis_value = 0.0
		KeybindManager.fresh_press(press)


func _menu_key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		get_viewport().push_input(event)

func _menu_pad(index: JoyButton) -> void:
	_pad(index, true)
	_pad(index, false)

func _check_input_panel(dialog, options: Control, guide := false) -> void:
	var ink := preload("res://scripts/ui/SummitUI.gd")
	var inside: Rect2 = dialog.leaf.get_global_rect().grow(-16)
	_expect(get_viewport().get_visible_rect().encloses(dialog.leaf.get_global_rect()), "whole input guide fits in the viewport")
	var emphasis := dialog.binding.get_theme_font("font") as FontVariation
	_expect(emphasis and emphasis.base_font == ink.ROMAN_FACE and emphasis.variation_embolden > 0
			and emphasis.fallbacks[0] == ink.BRUSH_FACE
			and dialog.heading.get_theme_font("font") == ink.BRUSH_FACE and dialog.heading.get_theme_font_size("font_size") >= 40,
			"lettered title and bold print binding for input settings")
	_expect(options.first.get_focus_mode_with_override() == Control.FOCUS_NONE, "focus stays in input settings")
	if guide:
		_expect(dialog.sensitivity_slider.has_focus() and dialog.binding.text.ends_with("%")
				and "左摇杆" in dialog.hint_label.text, "stick movement and sensitivity are visible on entry")
		_menu_pad(JOY_BUTTON_LEFT_SHOULDER)
		_menu_pad(JOY_BUTTON_RIGHT_SHOULDER)
		_menu_pad(JOY_BUTTON_DPAD_DOWN)
	else:
		_menu_key(KEY_LEFT)
		_menu_key(KEY_RIGHT)
	var seen := {}
	for group in dialog.GROUPS.size():
		await _frames(1)
		_expect(dialog.page == group, "both page directions work")
		var count := 0
		for i in KeybindManager.ACTIONS.size():
			var button := get_viewport().gui_get_focus_owner() as Button
			if button not in dialog._buttons.values(): break
			var action: String = dialog._buttons.find_key(button)
			_expect(not seen.has(action) and button.is_visible_in_tree() and button.text == KeybindManager.get_action_label(action),
					"reading order reaches " + action)
			var expected := KeybindManager.get_gamepad_text(action).trim_prefix("手柄 ") if guide else KeybindManager.get_display_text(action)
			_expect(dialog.selected == action and dialog.binding.text == expected, "current device shows " + action)
			if guide and action == "open_pack":
				_expect(expected == "左扳机 LT", "backpack defaults to the left trigger")
			for text in [button, dialog.binding, dialog.device, dialog.hint_label, dialog.heading, dialog.page_number, dialog.reset, dialog.back]:
				var expected_face: Font = ink.BRUSH_FACE if text == dialog.heading else ink.PRINT_FACE
				if text == dialog.binding: expected_face = emphasis
				_expect(text.is_visible_in_tree() and inside.encloses(text.get_global_rect())
						and text.get_theme_font("font") == expected_face and text.get_theme_font_size("font_size") >= 28,
						"readable inside the guide " + text.text)
			seen[action] = true
			count += 1
			if guide: _menu_pad(JOY_BUTTON_DPAD_DOWN)
			else: _menu_key(KEY_DOWN)
		_expect(count > 0 and count <= 4 and dialog.reset.has_focus(), "a short action list leads to the footer")
		if guide: _menu_pad(JOY_BUTTON_RIGHT_SHOULDER)
		else: _menu_key(KEY_PAGEDOWN)
	for entry in KeybindManager.get_actions():
		_expect(seen.has(entry.action), "reachable input action " + entry.action)
	_expect(dialog.page == 0, "pages wrap back to the start")

func _check_capture(keys) -> void:
	_menu_key(KEY_DOWN)
	_menu_key(KEY_DOWN)
	_menu_key(KEY_ENTER)
	await _frames(2)
	_menu_key(KEY_D)
	_expect(keys._listening_action == "jump" and "向右移动" in keys.hint_label.text
			and KeybindManager.get_primary_keycode("jump") == KEY_SPACE, "reject an occupied key without leaving capture")
	_menu_key(KEY_ESCAPE)
	_expect(keys._listening_action.is_empty() and keys._buttons.jump.has_focus(), "escape returns to the same action")
	_menu_pad(JOY_BUTTON_A)
	await _frames(2)
	_menu_pad(JOY_BUTTON_RIGHT_SHOULDER)
	_expect(keys.page == 0 and keys.binding.text == "右肩键" and KeybindManager.get_gamepad_text("minimap_zoom_out") == "手柄 A",
			"capturing a shoulder swaps actions without turning the page")
	_menu_key(KEY_ENTER)
	await _frames(2)
	_menu_key(KEY_BACKSPACE)
	_expect(KeybindManager.get_gamepad_text("jump") == "手柄 A" and KeybindManager.get_gamepad_text("minimap_zoom_out") == "右肩键",
			"backspace restores the displaced shoulder")
	if Input.get_connected_joypads().is_empty():
		_menu_pad(JOY_BUTTON_DPAD_DOWN)
		_expect(keys.binding.text == "左摇杆按下 / RT", "the extra brake remains visible")
		Input.joy_connection_changed.emit(0, false)
		_expect(keys.binding.text == "S" and keys._buttons.brake.has_focus(), "last disconnect restores keyboard prompts in place")

func _tower() -> void:
	var map = load("res://scenes/maps/BlizzardHighlands.tscn").instantiate()
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	var rider: CharacterBody2D = map._player
	for mob in map.get_children():
		if mob is CharacterBody2D and mob != rider: mob.queue_free()
	rider.travel_rescue_passage(Vector2(818,702))
	await _frames(75)
	_expect(rider.is_on_floor() and rider.position.y>724 and absf(rider.position.x-818)<54,"low road stays grounded "+str(rider.position))
	Input.action_press("jump")
	await _frames(9)
	Input.action_release("jump")
	Input.action_press("brake")
	await _frames(57)
	Input.action_release("brake")
	_expect(rider.position.y>724,"aborted ascent returns to low road "+str(rider.position))
	Input.action_press("jump")
	await _frames(8)
	Input.action_release("jump")
	await _frames(96)
	_expect(rider.is_on_floor() and absf(rider.position.y-385)<14,"jump reaches tower "+str(rider.position))
	await _ski(rider,1250)
	_expect(rider.position.y<302,"crest is skiable "+str(rider.position))
	const Caches := preload("res://scripts/systems/HiddenCache.gd")
	var base: float = rider.edge_window()
	for i in 3: GameManager.set_story_flag(Caches._TRAIL_CACHE_IDS[i],true)
	_expect(is_equal_approx(rider.edge_window(),base+0.15),"three trail pieces extend the stored edge")
	for i in 3: GameManager.set_story_flag(Caches._TRAIL_CACHE_IDS[i],false)
	var mini = map.get_node("HUD/Minimap")
	_expect(not mini.panel.visible,"pocket map starts stowed")
	_pad(JOY_BUTTON_RIGHT_STICK,true)
	_expect(mini.panel.visible,"stick opens pocket map")
	_pad(JOY_BUTTON_RIGHT_STICK,false)
	_expect(not mini.panel.visible,"release stows map")
	_check_pocket_holds(mini)
	_pad(JOY_BUTTON_BACK,true)
	_pad(JOY_BUTTON_BACK,false)
	for i in 4:
		_pad(JOY_BUTTON_LEFT_SHOULDER,true)
		_pad(JOY_BUTTON_LEFT_SHOULDER,false)
	_expect(mini.full_map.is_open() and mini.full_map._zoom>1.79,"shoulder zoom enters survey")
	var direction := InputEventJoypadButton.new()
	direction.button_index = JOY_BUTTON_DPAD_RIGHT
	KeybindManager.set_primary_event("open_map", direction)
	_pad(JOY_BUTTON_DPAD_RIGHT,true)
	_pad(JOY_BUTTON_DPAD_RIGHT,false)
	_expect(mini.full_map.is_open() and get_tree().paused, "a rebound direction navigates instead of closing the chart")
	KeybindManager.reset_to_default()
	_pad(JOY_BUTTON_B,true)
	_pad(JOY_BUTTON_B,false)
	_expect(not get_tree().paused and not mini.full_map.is_open(),"B returns to play")
	get_tree().current_scene = self
	map.free()
	await _frames(4)

func _check_pocket_holds(mini: CanvasLayer) -> void:
	var tab := InputEventKey.new()
	tab.physical_keycode = KEY_TAB
	tab.pressed = true
	_pad(JOY_BUTTON_RIGHT_STICK, true, 3)
	_pad(JOY_BUTTON_RIGHT_STICK, false, 4)
	_expect(mini.panel.visible, "a release from another pad does not stow the map")
	_pad(JOY_BUTTON_RIGHT_STICK, true, 4)
	Input.joy_connection_changed.emit(3, false)
	_expect(mini.panel.visible, "a second pad can keep holding the map")
	Input.joy_connection_changed.emit(4, false)
	_expect(not mini.panel.visible and not get_tree().has_group("pocket_chart"), "the last disconnect clears the map corner")
	Input.joy_connection_changed.emit(3, true)
	_pad(JOY_BUTTON_RIGHT_STICK, true, 3)
	get_viewport().push_input(tab)
	Input.joy_connection_changed.emit(3, false)
	_expect(mini.panel.visible, "disconnect cannot cancel a keyboard hold")
	tab.pressed = false
	get_viewport().push_input(tab)
	_expect(not mini.panel.visible, "release Tab to stow after disconnect")


func _pad(index: JoyButton, pressed: bool, device := 0) -> void:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = index
	event.pressed = pressed
	get_viewport().push_input(event)

func _choir() -> void:
	GameManager.set_story_flag("cast_hammers_caught")
	GameManager.set_story_flag("cast_conductor_silenced", false)
	SceneManager._spawn_point_name = "DefaultSpawn"
	var map = preload("res://scenes/maps/IceCave.tscn").instantiate()
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	var rider = map._player
	for path in ["CastRest", "Counterpoise/FurnaceRest"]:
		var camp = map.get_node(path)
		rider.travel_rescue_passage(camp.global_position + Vector2.UP*12)
		await _frames(65)
		_expect(InteractionFocus.focused == camp and camp.has_nearby_player(), "reachable " + path)
		if path == "CastRest" and camp._rest_menu.open_menu():
			var rest = camp._rest_menu
			rest._choices.get_node("Refit").pressed.emit()
			_expect(rest._bench.visible and get_tree().paused, "foundry artisan opens")
			rest._bench.back()
			_expect(rest._screen.visible and get_tree().paused, "return to the same rest")
			rest.close_menu()
	var saved := GameManager.respawn_position
	var arch := "Counterpoise/ChoirArch"
	rider.travel_rescue_passage(map.get_node(arch).global_position + Vector2.UP*29)
	await _frames(40)
	_press_interact()
	await _frames(70)
	_expect(map.can_retry_court() and map.has_node("Choir/BronzeCantor"), "optional choir is a live court")
	if map.can_retry_court():
		var toast = NotificationManager._notification_instance
		NotificationManager.show_item_acquired("精炼霜铁", "", "霜铁 +1")
		rider.die()
		await _frames(30)
		_expect(not toast.panel.is_visible_in_tree() and is_zero_approx(toast._elapsed),
			"the receipt waits during the death animation")
		await _frames(135)
		map = get_tree().current_scene
		_expect(toast.panel.is_visible_in_tree() and toast.effect_label.text == "霜铁 +1",
			"the same receipt resumes at the choir entrance")
		_expect(InteractionFocus.focused == map.get_node(arch) and not map.can_retry_court(), "retry at choir, not primary court")
		_expect(saved == GameManager.respawn_position, "choir keeps previous camp")
		_press_interact()
		await _frames(65)
		_expect(map.can_retry_court(), "re-enter the choir")
	get_tree().current_scene = self
	map.free()
	await _frames(5)


func _retry(chapter: String) -> void:
	var path := "res://scenes/maps/"+chapter+".tscn"
	var gate := "VaultMouth" if chapter=="GlacierMaze" else "CourtMouth"
	var id := ["boss1","boss2","boss3","final_boss"][["GlacierMaze","BlizzardHighlands","IceCave","SnowyPeak"].find(chapter)] as String
	GameManager.set_story_flag(id+"_defeated",false)
	GameManager.set_story_flag(id+"_intro_seen",true)
	GameManager.respawn_scene = "res://scenes/maps/TestMap.tscn"
	GameManager.respawn_position = Vector2(311,707)
	SceneManager._spawn_point_name = "DefaultSpawn"
	if chapter in ["BlizzardHighlands","SnowyPeak"]:
		GameManager.set_story_flag("rescue_flag_run_crossed" if chapter == "BlizzardHighlands" else "rescue_crown_run_crossed")
	var map = load(path).instantiate()
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	if chapter == "IceCave":
		_expect(not map.has_node("GeneratedBoss3ArenaLayout") and map.has_node("FloorMidD"),
			"the public approach has no second arena floor or grille")
		_expect(map.get_node("CourtEntry").position.y < -8000 and map.get_node("CourtReturn").locked() and not map.get_node("CourtReturn").can_focus(),
			"the only sealed entrance is inside the crucible")
	var drop_policy: bool = map.drop_equipment_on_death
	for enabled in [true, false]:
		map.drop_equipment_on_death = enabled
		_expect(map._player._should_drop_equipment_on_death() == enabled, chapter+" honors the room's drop policy")
	map.drop_equipment_on_death = drop_policy
	map._player.travel_rescue_passage(map.get_node(gate).position+Vector2.UP*29)
	await _frames(40)
	_press_interact()
	await _frames(55)
	_expect(map.can_retry_court(),chapter+" retry only in live court")
	if map.can_retry_court():
		map._player.die()
		var start := Engine.get_physics_frames()
		await _frames(160)
		map = get_tree().current_scene
		_expect(map.scene_file_path==path and InteractionFocus.focused==map.get_node(gate),chapter+" respawn at entrance")
		_expect(GameManager.respawn_position==Vector2(311,707) and GameManager.respawn_scene.ends_with("TestMap.tscn"),chapter+" keep saved camp")
		_press_interact()
		await _frames(55)
		var elapsed := (Engine.get_physics_frames()-start)/60.0
		print("RETRY ",chapter," reentry check at ",elapsed,"s")
		_expect(map.can_retry_court() and elapsed<30,chapter+" re-enter")
		var attempts := PlaytestTelemetry._events_of_type("court_entry")
		_expect(not attempts.is_empty() and attempts.back().has("retry_seconds"),chapter+" measured retry")
		GameManager.set_story_flag(id+"_defeated",true)
		_expect(not map.can_retry_court(),chapter+" no retry after victory")
	get_tree().current_scene = self
	map.free()
	await _frames(5)
