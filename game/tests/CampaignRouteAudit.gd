extends Node2D

var failures: Array[String] = []

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	print("Campaign QA user dir: ", OS.get_user_data_dir())
	# Map entry can autosave. Never run a traversal over an existing player's file.
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-") or FileAccess.file_exists(SaveSystem.SAVE_PATH):
		push_error("CampaignRouteAudit requires an empty disposable user directory")
		get_tree().quit(2)
		return
	var yard = _load_map("TestMap", true)
	await _check_travel_journal(yard)
	await _check_patrol_floor(yard)
	await _slide_to(yard, 1190)
	_check(GameManager.player_hp == GameManager.player_max_hp, "first trough crosses without damage")
	await _check_post_road(yard)
	await _check_note_focus(yard)
	await _check_gorge_return(yard)
	yard.free()
	await get_tree().physics_frame

	var glacier = _load_map("GlacierMaze")
	await _slide_to(glacier, 810)
	var beacon = glacier.get_node("LightMeltCampBeacon")
	_check(glacier._player.position.distance_to(beacon.position) < beacon.interaction_radius, "beacon reachable from camp floor")
	var relay = glacier.get_node("CampRelayLift")
	_check(not relay.is_active(), "the cold hoist waits for the camp fire")
	var shop = glacier.get_node("ShopMerchant")
	glacier._player.position = Vector2(509, 852)
	glacier._player.velocity = Vector2.ZERO
	for i in range(6):
		await get_tree().physics_frame
	_check(InteractionFocus.focused == shop, "camp shop can be targeted from the snow")
	_tap_interact()
	await get_tree().process_frame
	_check(shop.has_open_panel(), "camp trader opens with the same world action")
	_tap_interact()
	await get_tree().process_frame
	_check(not shop.has_open_panel(), "camp trader returns control to the map")
	_check(glacier.get_node("IceSpikeTrapA").visible and glacier.get_node("IceSpikeTrapB").monitoring, "low route starts frozen")
	beacon.interact(false, false)
	_check(relay.is_active(), "the same repair opens the route up")
	await get_tree().process_frame
	_check(not glacier.get_node("IceSpikeTrapA").visible and not glacier.get_node("IceSpikeTrapB").monitoring, "beacon melts both hazards")
	_check(glacier.get_node("IceSpikeTrapC").visible and glacier.get_node("IceSpikeTrapC").monitoring, "speed route keeps its hazard")
	glacier.free()
	await get_tree().physics_frame
	glacier = _load_map("GlacierMaze")
	await get_tree().process_frame
	_check(not glacier.get_node("IceSpikeTrapA").monitoring, "melt persists on revisit")
	_check(glacier.get_node("CampRelayLift").is_active(), "the camp hoist stays unlocked on revisit")
	glacier._player.position = Vector2(570, 841)
	glacier._player.velocity = Vector2.ZERO
	var reached_patrol_steps := false
	for i in range(690):
		await get_tree().physics_frame
		if glacier._player.is_on_floor() and glacier._player.position.y < 503:
			reached_patrol_steps = true
			break
	_check(reached_patrol_steps, "repaired camp hoist lifts a real rider to the patrol stairs")
	await _slide_to(glacier, 644)
	_check(glacier._player.position.y < 525, "camp rider can step onto HighStepA")
	glacier._player.position = Vector2(1870, 242)
	glacier._player.velocity = Vector2.ZERO
	await _slide_to(glacier, 2110)
	_check(glacier._player.position.y < 270, "patrol footbridge joins both upper shelves without dropping the rider")
	glacier.free()
	await get_tree().physics_frame

	var ridge = _load_map("BlizzardHighlands")
	await get_tree().physics_frame
	for pair in [["VaneKite", "CalibrateWatchtowerWindVane"], ["SpillwayKite", "FrontcourtShortcutSeal"]]:
		var sentry := ridge.get_node(pair[0]) as Node2D
		var fixture := ridge.get_node(pair[1]) as Node2D
		_check(sentry.position.y < fixture.position.y - 120.0, "%s leaves the approach unobstructed" % pair[1])
	_check(not ridge.get_node("HUD/Minimap/Panel").get_global_rect().intersects(ridge._wind_vane.get_global_rect()), "wind status leaves clear space below minimap")
	var soldier = ridge.get_node("GullyReel")
	var base_soldier = load("res://scenes/enemies/ReelRunner.tscn").instantiate()
	_check(soldier.max_hp == roundi(base_soldier.max_hp * 1.18) and soldier.attack_damage == roundi(base_soldier.attack_damage * 1.10), "actual highland reel receives separate chapter curves")
	base_soldier.free()
	var gate = ridge.get_node("PortalToIceCave")
	_check(not gate._is_unlocked(), "guardian still gates cave")
	await _check_survey_lake(ridge)
	_check(not gate._is_unlocked(), "the optional lake never unlocks the cave portal")
	GameManager.set_story_flag("boss2_defeated", true)
	_check(gate._is_unlocked(), "guardian alone opens cave on a no-purchase run")
	_check(not ridge._is_cold_exposed(Vector2(1700, 800)) and not ridge._is_cold_exposed(Vector2(1700, 540))
			and ridge._is_cold_exposed(Vector2(2200, 540)) and ridge._is_cold_exposed(Vector2(2200, 815)),
		"both routes lose warmth beyond their windbreaks")
	ridge._wind_timer = 2.8
	ridge._update_wind(0.0)
	_check(not ridge._tailwind_active, "normal gust ends at two seconds")
	ridge.get_node("CalibrateWatchtowerWindVane").interact(false, false)
	ridge._update_wind(0.0)
	_check(ridge._tailwind_active, "wind station extends the actual gust")
	var letter = ridge.get_node("PaperNoteWindOutpost")
	ridge._player.position = letter.position + Vector2.UP * 32
	ridge._player.velocity = Vector2.ZERO
	for i in 12:
		await get_tree().physics_frame
	_check(ridge._player.is_on_floor() and InteractionFocus.focused == letter, "wind letter is reachable on snow, clear of the supply station")
	_tap_interact()
	await get_tree().process_frame
	_check(letter.has_open_panel(), "wind letter opens from the lee of the ridge")
	if letter.has_open_panel():
		_tap_interact()
		await get_tree().process_frame
	await _slide_to(ridge, 1860)
	_check(ridge._player.position.y < 849, "the route from the outpost letter to the supply station has no crevasse")
	ridge.free()
	await get_tree().physics_frame
	var cave = _load_map("IceCave")
	await _slide_to(cave, 746)
	var lantern = cave.get_node("RelightBlueEntranceLantern")
	_check(cave._player.position.distance_to(lantern.position) < lantern.interaction_radius, "entrance lamp reachable from the shelf")
	lantern.interact(false, false)
	Input.action_press("brake")
	for i in range(90):
		await get_tree().physics_frame
	var still: Vector2 = cave._darkness_material.get_shader_parameter("half_size")
	Input.action_release("brake")
	for i in range(40):
		await get_tree().physics_frame
	var moving: Vector2 = cave._darkness_material.get_shader_parameter("half_size")
	_check(still.x > moving.x + 70.0, "braking actually opens the cave shader aperture")
	cave.free()
	await get_tree().physics_frame
	var peak = _load_map("SnowyPeak")
	_check(not peak.get_node("HUD/Minimap/Panel").get_global_rect().intersects(peak._descent_status_label.get_global_rect()), "descent status leaves clear space below minimap")
	_check(not peak._is_cold_exposed(Vector2(3500, 260)), "no ambient damage in final duel")
	GameManager.set_story_flag("final_boss_defeated", true)
	_check(not peak._is_cold_exposed(Vector2(1450, 400)), "storm stays calm on return")
	peak._configure_final_boss_flow()
	GameManager.set_story_flag("summit_cable_winch_started", true)
	peak.get_node("CableCar2")._wait = 100.0
	await _check_descent_lift(peak, "CableCar1", 4720)
	await _check_descent_lift(peak, "CableCar2", 6380)
	GameManager.set_story_flag("summit_cable_winch_started", false)
	peak.free()
	await get_tree().physics_frame
	GameManager.set_story_flag("descent_homecoming_complete", true)
	GameManager.set_story_flag("ending_village_intro_seen", true)
	var village = _load_map("EndingVillage")
	var lamps = village.get_node("VillageSignalWire").get_children()
	_check(lamps.size() == 5 and lamps[1].lit and lamps[2].lit and not lamps[0].lit and lamps[3].lit and not lamps[4].lit, "partial run lights exactly its own stations")
	_check(village.get_node("ChildNpc").get_resolved_dialogue().contains("营地、风门、矿井"), "village remembers specific repairs")
	village.free()
	await get_tree().create_timer(3.0).timeout
	SoundManager._release_all_audio_for_shutdown()
	if FileAccess.file_exists(SaveSystem.SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveSystem.SAVE_PATH))
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("CAMPAIGN_ROUTE_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)

func _load_map(map_name: String, at_root := false):
	var map = load("res://scenes/maps/%s.tscn" % map_name).instantiate()
	map.area_title = ""
	if at_root:
		get_tree().root.add_child(map)
	else:
		add_child(map)
	return map

func _check_travel_journal(map) -> void:
	var previous := get_tree().current_scene
	get_tree().current_scene = map
	await get_tree().process_frame
	var hud = map.get_node("HUD")
	_check(not hud.has_node("ObjectivePanel") and hud.hp_bar.visible, "exploration keeps health but no objective plaque")
	var menu = hud.get_node("PauseLayer/PauseOverlay")
	menu.open_menu()
	menu.get_node("VBox/JournalBtn").pressed.emit()
	_check(menu.get_node("Journal").visible and not menu.get_node("VBox").visible, "the journal opens only on request")
	_check(not menu.get_node("Journal/Page/Route").text.is_empty() and menu.get_node("Journal/Page/Stats").text.contains("金币"), "route and numbers remain retrievable")
	menu.get_node("Journal/Page/Back").pressed.emit()
	_check(menu.get_node("VBox/JournalBtn").has_focus(), "closing the notebook restores its place in the menu")
	_check(get_tree().paused and menu.get_node("VBox").visible, "closing the notebook leaves the pause menu in control")
	menu.close_menu()
	get_tree().current_scene = previous
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	pad.pressed = true
	KeybindManager._input(pad)
	_check(KeybindManager.get_prompt_text("interact") == "B", "a controller shows one face button")
	var key := InputEventKey.new()
	key.keycode = KEY_D
	key.pressed = true
	KeybindManager._input(key)
	_check(KeybindManager.get_prompt_text("interact") == "F", "keyboard prompt returns to the bound key")

func _check_gorge_return(map) -> void:
	var p = map.get_node("Player")
	var box = map.get_node("HiddenCacheEntryObservatory")
	_check(not SkillManager.can_double_jump(), "return lesson starts without the backflip")
	p.travel_rescue_passage(Vector2(4550, 515))
	for i in 24: await get_tree().physics_frame
	Input.action_press("jump")
	var highest: float = p.position.y
	for i in 70:
		await get_tree().physics_frame
		highest = minf(highest, p.position.y)
		_check(not box.can_focus() and InteractionFocus._nearest_target(p, true) != box,
			"one spring never takes a high shelf through the floor")
	Input.action_release("jump")
	_check(highest > 360 and p.is_on_floor(), "the first lift gorge visit leaves the observatory for later")
	p.travel_rescue_passage(Vector2(4728, 831))
	var landed := false
	for i in 145:
		await get_tree().physics_frame
		if p.is_on_floor() and p.position.x > 4762 and p.position.y < 631:
			landed = true
			break
	_check(landed, "a neutral skier floats onto the east rim, not back into the flue: " + str(p.position))

func _check_post_road(map) -> void:
	var p: CharacterBody2D = map.get_node("Player")
	var lift: AnimatableBody2D = map.get_node("MailLift")
	var upper = map.get_node("HiddenCacheEntryValleyUpper")
	p.position = upper.position + Vector2.DOWN * 110
	p.velocity = Vector2.ZERO
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(p.position.distance_to(upper.position) < upper.interaction_radius and not upper.can_focus(),
		"passing just beneath the lip cannot target the upper cache")
	var portal: Area2D = map.get_node("PortalToGlacier")
	_check(portal.get("target_scene") == "res://scenes/maps/GlacierMaze.tscn", "east gate leads into the glacier")
	portal.set("target_scene", "") # Observe contact without replacing the audit scene.
	p.position = Vector2(5380, 645)
	p.velocity = Vector2.ZERO
	var hp := GameManager.player_hp
	await _slide_to(map, 7840)
	_check(hp - GameManager.player_hp == 28, "an unbraked crossing at the postal patrol costs one full-speed impact")
	_check(p.position.y > 610 and p.position.y < 690, "low road reaches the east station on skis")
	_check(GameManager.respawn_position.distance_to(map.get_node("PostHouseRest").position) < 150, "sheltered inn registers as a checkpoint")
	await _slide_to(map, 7920)
	await get_tree().physics_frame
	_check(portal.overlaps_body(p), "low road enters the east gate without a jump")
	p.position = Vector2(5735, 745)
	p.velocity = Vector2.ZERO
	var rode := false
	var highest_y := p.position.y
	for i in range(760):
		await get_tree().physics_frame
		highest_y = minf(highest_y, p.position.y)
		if p.is_on_floor() and p.position.y < 330 and lift.position.y < 350:
			rode = true
			break
	_check(rode, "west lift picks up rider (highest y=%.1f, lift=%s)" % [highest_y, lift.position])
	await _slide_to(map, 6470)
	_check(p.position.y < 350, "rider can disembark directly onto upper deck")
	Input.action_press("jump")
	await get_tree().physics_frame
	Input.action_release("jump")
	await _slide_to(map, 6830)
	_check(p.position.distance_to(map.get_node("Mailbag").position) < 100, "a single normal jump reaches the postal reward")
	_tap_interact()
	await get_tree().process_frame
	_check(GameManager.has_story_flag("viaduct_last_mailbag"), "mailbag reward can actually be collected on the bridge")
	var mini = map.get_node("HUD/Minimap")
	var local: Dictionary = mini._get_room_map_transform()
	mini._minimap_scale = mini.SCALE_MIN
	var overview: Dictionary = mini._get_room_map_transform()
	_check(local.scale > overview.scale * 2.0, "default minimap separates floors; minimum zoom fits the whole mountain")
	_check(mini._world_to_room_map(p.position, local).distance_to(Vector2(150, 81)) < 85, "local map keeps the rider in view")
	mini._minimap_scale = mini.LOCAL_ZOOM
	await _slide_to(map, 7880)
	_check(p.position.y > 605, "east approach rejoins the snow before the portal: %s" % p.position)
	await _slide_to(map, 7920)
	await get_tree().physics_frame
	_check(portal.overlaps_body(p), "upper descent enters the same east gate")
	p.velocity = Vector2.ZERO
	Input.action_press("move_left")
	for frame in range(700):
		await get_tree().physics_frame
		if p.position.x < 7000:
			break
	Input.action_release("move_left")
	_check(p.position.x < 7000 and p.position.y < 340, "east station can ski back up to mail deck without a jump: %s" % p.position)
	_check(not GameManager.has_story_flag("viaduct_mail_delivered"), "east gate does not require delivery or auto-deliver on pickup")
	p.position = map.get_node("PostHouseRest").position - Vector2(0, 22)
	p.velocity = Vector2.ZERO
	for i in range(6):
		await get_tree().physics_frame
	_tap_interact()
	var rest = map.get_node("PostHouseRest")._rest_menu
	_check(rest.is_open(), "postal inn has a usable rest menu")
	_check(rest.restore_and_save(false), "the inn can confirm its rest action")
	_check(GameManager.has_story_flag("viaduct_mail_delivered") and StoryLogManager.read_entries.has("viaduct_last_delivery"), "choosing to rest delivers the bag and records the reply")

func _check_patrol_floor(map) -> void:
	var rig := Node2D.new()
	rig.position = Vector2(-1600, 500)
	map.add_child(rig)
	for top in [-62.0, 0.0]:
		var slab := StaticBody2D.new()
		var col := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = Vector2(160, 6)
		col.shape = box
		col.position.y = top + 3
		slab.add_child(col)
		rig.add_child(slab)
	await get_tree().physics_frame
	var guard = preload("res://scenes/enemies/SnowmanSoldier.tscn").instantiate()
	guard.position = Vector2(0, -23)
	guard.patrol_range = 300
	rig.add_child(guard)
	map._place_enemy_safely(guard, guard.global_position)
	_check(absf(guard.position.y + 22) < 1.0, "stacked shelves keep the guard on its authored floor, not on the roof")
	var furthest := 0.0
	var turned_back := false
	var stayed_on_ledge := true
	for frame in range(310):
		await get_tree().physics_frame
		furthest = maxf(furthest, guard.position.x)
		turned_back = turned_back or (furthest > 42 and guard.position.x < 0)
		stayed_on_ledge = stayed_on_ledge and absf(guard.position.y + 22) < 2
	_check(stayed_on_ledge and turned_back, "patrol turns around before the snow shelf ends")
	rig.free()

func _check_note_focus(map) -> void:
	var p: CharacterBody2D = map.get_node("Player")
	p.position = Vector2(998, 684)
	p.velocity = Vector2.ZERO
	var note = map.get_node("PaperNoteTraining")
	var stone = map.get_node("StorySteleIntro")
	for i in range(8):
		await get_tree().physics_frame
	_check(stone.can_focus() and note.can_focus(), "fixture is within both real interaction ranges")
	_check(not note.prompt_label.visible and not stone.prompt_label.visible and
		InteractionFocus.caption.visible and InteractionFocus.caption.text == note.prompt_label.text,
		"only the focused letter appears in the bottom caption, never over terrain")
	p.velocity.x = 450
	InteractionFocus._process(1.0 / 60.0)
	_check(not InteractionFocus.caption.visible and InteractionFocus.focused == note,
		"a fast pass does not flash text or discard the interaction")
	p.velocity.x = 0
	_tap_interact()
	await get_tree().process_frame
	_check(note.has_open_panel() and get_tree().paused and not stone._showing_quote, "one press opens just the letter")
	_tap_interact()
	await get_tree().process_frame
	_check(not note.has_open_panel() and not get_tree().paused and not stone._showing_quote, "closing the letter does not activate the stone")

func _tap_interact() -> void:
	var event := InputEventAction.new()
	event.action = "interact"
	event.pressed = true
	get_viewport().push_input(event)
	event = event.duplicate()
	event.pressed = false
	get_viewport().push_input(event)

func _check_survey_lake(map) -> void:
	var p: CharacterBody2D = map.get_node("Player")
	var mini = map.get_node("HUD/Minimap")
	var lift = map.get_node("SurveyLake/ReturnLift")
	p.position = Vector2(3400, 700)
	p.velocity = Vector2.ZERO
	await _slide_to(map, 5440)
	_check(GameManager.current_room_id == "gauge_basin", "forecourt slope leads to the lake")
	_check(not GameManager.is_room_discovered(map.scene_file_path, "gauge_traverse"), "lake floor does not reveal the gallery overhead")
	_check(mini._survey.runs.has("gauge_basin") and mini._survey.runs.has("gauge_traverse"), "both traversable heights have surveyed ground")
	_check(not mini._is_position_in_discovered_room(Vector2(6370,382)), "upper fieldbook stays hidden from lower-route minimap")
	_check(not lift.is_active(), "east hoist awaits repair")
	await _slide_to(map, 7443)
	Input.action_press("brake")
	for i in 10:
		await get_tree().physics_frame
	_check(InteractionFocus.focused == map.get_node("RaiseLakeGauge"), "rider can reach the winch from the snow")
	_tap_interact()
	var rode := false
	for i in 680:
		await get_tree().physics_frame
		if p.is_on_floor() and p.position.y < 410 and lift.position.y < 442:
			rode = true
			break
	Input.action_release("brake")
	_check(rode, "repaired lake lift carries a standing rider to north bank: %s" % p.position)
	await _ski_west(p, 6385)
	_check(p.position.y < 445 and InteractionFocus.focused == map.get_node("SurveyLake/GaugeBook"), "upper deck reaches fieldbook without a precision jump: %s" % p.position)
	_tap_interact()
	_check(GameManager.has_story_flag("highland_survey_fieldbook"), "fieldbook can be claimed from gallery")
	var local: Dictionary = mini._get_room_map_transform()
	var waterline: Vector2 = mini._world_to_room_map(Vector2(p.position.x,935),local)
	_check(waterline.y > 8 and waterline.y < mini.MAP_HEIGHT-30, "after exploring both shores the default map frames the lake below the rider")
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_WHEEL_UP
	mini._on_chart_input(click)
	_check(is_equal_approx(mini._minimap_scale,mini.LOCAL_ZOOM) and not mini.panel.visible, "the stowed chart does not consume scrolling")
	var toggle := InputEventAction.new()
	toggle.action = "toggle_minimap"
	toggle.pressed = true
	mini._unhandled_input(toggle)
	mini._on_chart_input(click)
	_check(is_equal_approx(mini._minimap_scale, mini.LOCAL_ZOOM+mini.SCALE_STEP), "scrolling the chart zooms one step")
	click.button_index = MOUSE_BUTTON_LEFT
	mini._on_chart_input(click)
	_check(mini.full_map.is_open() and mini.full_map._is_position_in_discovered_room(p.position), "atlas resolves the same discovered floor as the local map")
	click.button_index = MOUSE_BUTTON_WHEEL_DOWN
	mini._on_chart_input(click)
	_check(is_equal_approx(mini._minimap_scale, mini.LOCAL_ZOOM+mini.SCALE_STEP), "an open atlas does not also zoom the HUD")
	mini.full_map.close_map()
	await _ski_west(p, 3730)
	_check(GameManager.current_room_id == "second_lock_wind_gate" and p.position.y < 360, "west snow tongue rejoins the upper wind gate: %s" % p.position)

func _ski_west(p: CharacterBody2D, goal_x: float) -> void:
	Input.action_press("move_left")
	for i in 1050:
		await get_tree().physics_frame
		if p.position.x <= goal_x:
			break
	Input.action_release("move_left")
	_check(p.position.x <= goal_x, "westward skiing reaches %.0f, stopped at %s" % [goal_x,p.position])

func _check_descent_lift(peak, id: String, goal: float) -> void:
	var car = peak.get_node(id)
	var rider := peak.get_node("Player") as CharacterBody2D
	rider.position = car.position + Vector2.UP * 46
	rider.velocity = Vector2.ZERO
	Input.action_press("brake")
	car._wait = 0.5
	var stayed_aboard := true
	for i in 330:
		await get_tree().physics_frame
		if i > 25 and (not rider.is_on_floor() or absf(rider.position.y - car.position.y + 34) > 6):
			stayed_aboard = false
		if car._dir < 0:
			break
	Input.action_release("brake")
	_check(stayed_aboard and car._dir < 0, "%s: the jet never launches a passenger" % id)
	await _slide_to(peak, goal)
	_check(rider.is_on_floor() and rider.position.y < 435, "%s: ski directly onto the upper road" % id)

func _slide_to(map, goal_x: float) -> void:
	var player := map.get_node("Player") as CharacterBody2D
	Input.action_press("move_right")
	for frame in range(1000):
		await get_tree().physics_frame
		if player.position.x >= goal_x:
			break
	Input.action_release("move_right")
	_check(player.position.x >= goal_x, "%s: plain right input reaches %.0f, stopped at %s" % [map.name, goal_x, player.position])

func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures.append(reason)
