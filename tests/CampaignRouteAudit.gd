extends Node2D

const Voice := preload("res://scripts/ui/TrailVoice.gd")
var failures: Array[String] = []
var _watched_cave: Node2D
var _light_error := 0.0

func _ready() -> void:
	process_priority = 10
	set_process(false)
	call_deferred("_run")

func _process(_delta: float) -> void:
	var view := get_viewport_rect().size
	var uv: Vector2 = _watched_cave._darkness_material.get_shader_parameter("center_uv")
	var rider: Vector2 = _watched_cave._player.get_global_transform_with_canvas().origin
	_light_error = maxf(_light_error, (uv * view).distance_to(rider))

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
	await _check_gorge_tablet(yard)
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
	_check(not ridge.has_node("SurveyLake/GaugeDraft"), "raising the gauge alone does not power the draft")
	_check(not gate._is_unlocked(), "the optional lake never unlocks the cave portal")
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
	# The lake test ends at the chapter threshold. Open the real gate only after moving away.
	StoryLogManager.record_entry("rescue_sail_record", "反针", "西窗补好了。", "风门", "手记", false)
	ridge._record_boss2_identity()
	ridge._on_boss2_defeated()
	var account: String = StoryLogManager.get_entry("boss_identity_second_lock").body
	_check("冰杖" in account and "铜盾" not in account and "摘手套" not in account and "西窗" not in account,
		"the window repair alone is not the felt behind the door")
	_check(gate._is_unlocked(), "guardian alone opens cave on a no-purchase run")
	for i in 12:
		await get_tree().physics_frame
	_check(not SceneManager.is_transitioning() and gate._returning == null,
		"opening the gate cannot pull a rider away from the outpost on a stale overlap")
	var draft = ridge.get_node_or_null("SurveyLake/GaugeDraft")
	_check(draft != null and ridge.get_node("HUD/Minimap")._survey.drafts.has(draft.survey_draft()),
		"calibrating the vane second adds the same shaft to the snow and the chart")
	_check(not ridge._is_cold_exposed(Vector2(8330,421)) and ridge._is_cold_exposed(Vector2(8540,421)),
		"the lee is confined to the rock arch")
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
	ridge = _load_map("BlizzardHighlands")
	_check(ridge.has_node("SurveyLake/GaugeDraft"), "the paired draft persists on re-entry")
	ridge.free()
	await get_tree().physics_frame
	var cave = _load_map("IceCave")
	_watched_cave = cave
	set_process(true)
	await _slide_to(cave, 746)
	set_process(false)
	_watched_cave = null
	_check(_light_error < 1.0, "the light stays on the moving skier after camera smoothing")
	var lantern = cave.get_node("RelightBlueEntranceLantern")
	_check(cave._player.position.distance_to(lantern.position) < lantern.interaction_radius, "entrance lamp reachable from the shelf")
	var foot: Vector2 = lantern.get_node("WorldObject").global_position
	var slope := get_world_2d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters2D.create(foot + Vector2.UP * 42, foot + Vector2.DOWN * 12, 1))
	_check(not slope.is_empty() and slope.collider == cave.get_node("SlopeMid1L")
		and foot.y > slope.position.y and foot.y - slope.position.y < 20,
		"the iron foot is set into the snow instead of floating at the fork")
	_check(cave._darkness_material.get_shader_parameter("darkness_color") == Color.BLACK,
		"the cave is opaque black beyond the feathered light")
	var matte: CanvasLayer = cave.get_node("CaveDarknessOverlay")
	_check(matte.get_node("SnowParticles").get_index() < matte.get_node("Veil").get_index()
		and matte.layer < cave.get_node("HUD").layer, "only the HUD is above the veil, not the snow")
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
	await _check_return_visits()
	await get_tree().create_timer(3.0).timeout
	SoundManager._release_all_audio_for_shutdown()
	if FileAccess.file_exists(SaveSystem.SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveSystem.SAVE_PATH))
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("CAMPAIGN_ROUTE_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)

func _visit():
	var village = _load_map("EndingVillage", true)
	get_tree().current_scene = village
	for i in 5:
		await get_tree().process_frame
	return village

func _leave(village: Node) -> void:
	get_tree().current_scene = self
	village.free()

func _check_return_visits() -> void:
	var remembered := GameManager.story_flags.duplicate()
	GameManager.story_flags.clear()
	var morning = await _visit()
	_check("汤还没开" in morning.get_node("GuideNpc").get_resolved_dialogue(), "first walk starts with the pot")
	_leave(morning)
	GameManager.set_story_flag("boss1_defeated")
	var thaw = await _visit()
	_check("第一道锁" in thaw.get_node("GuideNpc").get_resolved_dialogue()
			and "旧料子" in thaw.get_node("SmithNpc").get_resolved_dialogue(), "an open pass need not mean a lit station")
	_leave(thaw)
	GameManager.set_story_flag("boss1_defeated", false)
	GameManager.set_story_flag("glacier_melt_beacon_lit")
	var lit = await _visit()
	_check("推开了窗" in lit.get_node("GuideNpc").get_resolved_dialogue()
			and "营地" in lit.get_node("ChildNpc").get_resolved_dialogue(), "an early lamp keeps the child's count")
	_check(not StoryLogManager.is_read("firelight_home"), "a hillside errand is not the epilogue")
	_leave(lit)
	GameManager.story_flags = remembered
	var village = await _visit()
	_check(not StoryLogManager.is_read("firelight_home") and not village.has_node("HUD/Echo"), "no epilogue on the early village detour")
	_leave(village)
	GameManager.set_story_flag("descent_homecoming_complete")
	village = await _visit()
	var lamps = village.get_node("VillageSignalWire").get_children()
	_check(lamps.size() == 5 and lamps[1].lit and lamps[2].lit and not lamps[0].lit and lamps[3].lit and not lamps[4].lit, "partial run lights exactly its own stations")
	_check(village.get_node("ChildNpc").get_resolved_dialogue().contains("营地、风门、矿井"), "village remembers specific repairs")
	var child = village.get_node("ChildNpc")
	var skier = village.get_node("Player")
	var talk = village.get_node("HUD").dialogue
	skier.travel_rescue_passage(child.global_position + Vector2(-40, -47))
	await get_tree().create_timer(0.38).timeout
	_tap_interact()
	await get_tree().create_timer(0.5).timeout
	_check(not SceneManager.is_world_input_blocked() and not get_tree().paused and talk.visible
		and talk.speaker.text == child.display_name and talk.line.text == child.get_resolved_dialogue().get_slice("\n",0)
		and is_zero_approx(SceneManager._overlay.color.a), "the village stays playable under a named, local reply")
	_check(talk.speaker.get_theme_font("font") == SceneManager.get_ui_font()
		and talk.line.get_theme_font("font") == SceneManager.get_ui_font()
		and talk.speaker.get_global_rect().end.y <= talk.line.get_global_rect().position.y,
		"speaker and dialogue on separate lines in print")
	_check(talk.get_global_rect().encloses(talk.line.get_global_rect())
		and talk.line.get_line_count() == talk.line.get_visible_line_count()
		and talk.size.y < 210, "the first reply fits inside its painted frame")
	for i in child.get_resolved_dialogue().count("\n"):
		_tap_interact()
		await get_tree().create_timer(0.22).timeout
		_check(talk.line.text == child.get_resolved_dialogue().get_slice("\n",i+1), "one reply at a time")
		_check(talk.get_global_rect().encloses(talk.line.get_global_rect())
			and talk.line.get_line_count() == talk.line.get_visible_line_count(), "the same frame fits the next reply")
	_tap_interact()
	await get_tree().create_timer(0.24).timeout
	_check(not talk.visible and not SceneManager._conversation.visible and not get_tree().paused,
		"interact dismisses the conversation without pausing the route")
	SceneManager.show_inscription("白夜")
	_check(not SceneManager._conversation.speaker.visible, "a stone does not inherit the last speaker")
	_tap_interact()
	await get_tree().create_timer(5.3).timeout
	_check(SceneManager.is_world_input_blocked() and get_tree().paused and SceneManager._conversation.visible,
		"a stone ignores the opening press and stays beyond the old timeout")
	_tap_interact()
	for i in 2:
		await get_tree().process_frame
	_check(not SceneManager.is_world_input_blocked() and not get_tree().paused,
		"closing an inscription leaves no input lock")
	var first := StoryLogManager.get_entry("firelight_home")
	_check(not first.is_empty() and first.body.count("\n") == 0, "first homecoming before the collections")
	var echo := village.get_node_or_null("HUD/Echo") as Voice
	_check(echo != null and echo.line.text == first.body and not get_tree().paused, "a single line, not a modal")
	if echo:
		get_tree().paused = true
		await get_tree().process_frame
		_check(not echo.visible, "an open menu covers even the last echo")
		get_tree().paused = false
		# The simulated first lock also awarded ore. Its toast owns the lower edge first.
		for frame in 600:
			if not NotificationManager.is_busy():
				break
			_check(not echo.visible, "a pickup leaves the whole line for later")
			await get_tree().process_frame
		_check(not NotificationManager.is_busy(), "the keeper reward drains after unpausing")
		await get_tree().create_timer(0.55).timeout
		_check(echo.visible and echo.modulate.a > 0.95, "the line resumes after the menu closes")
		var hud = village.get_node("HUD")
		var original: String = echo.line.text
		hud.show_echo("铃声。", "村口")
		hud.show_echo("铃声。", "村口")
		hud.show_echo("白夜".repeat(27), "山顶")
		_check(echo.line.text == original and hud._waiting.size() == 2, "new lines wait and identical adjacent calls merge")
		await get_tree().create_timer(hud._echo_duration - hud._echo_time + 0.15).timeout
		_check(echo.line.text == "铃声。" and is_equal_approx(hud._echo_duration, 3.8), "short echo has a reading floor")
		await get_tree().create_timer(3.9).timeout
		_check(echo.speaker.text == "山顶" and is_equal_approx(hud._echo_duration, 7.2), "last line stays longer")
		await get_tree().create_timer(7.25).timeout
		_check(not village.has_node("HUD/Echo"), "the final echo clears without another action")
		hud.show_echo("铃声。", "村口")
		hud.show_echo("起手", "岚爪")
		hud.show_echo("回声", "井底")
		hud.show_echo("旧识", "岚爪")
		hud.keeper_farewell("霜落", "岚爪")
		_check(hud._echo.speaker.text == "村口" and hud._waiting.size() == 2
			and hud._waiting[0].line == "霜落", "replace only queued keeper lines, in place")
		hud._next_echo()
		hud.keeper_farewell("松开牵绳", "岚爪")
		_check(hud._echo.line.text == "松开牵绳" and hud._waiting.size() == 1
			and hud._waiting[0].title == "井底", "a quick victory never discards an unrelated echo")
	_leave(village)

	# Arrive in a different order from the paragraphs, once more with nothing new.
	const Lamps := preload("res://scripts/systems/ReturnLamp.gd")
	var seen: Array[String] = []
	var watch := func(id: String): seen.append(id)
	StoryLogManager.entry_read.connect(watch)
	for step in 4:
		if step < 2:
			var ids := StoryLogManager.LOCKKEEPER_RECORD_IDS if step == 0 else StoryLogManager.MENTOR_ACTION_IDS
			for id in ids:
				if not StoryLogManager.is_read(id):
					StoryLogManager.record_entry(id, id, id, "山里", "手记", false)
		elif step == 2:
			await _check_lesson_rewards()
			for plate in ["plate_post", "plate_ice", "plate_wind", "plate_forge", "plate_lune"]:
				StoryLogManager.record_entry(plate, plate, plate, "山里", "底片", false)
		StoryLogManager.bookmark = "lockkeeper_first_archive"
		StoryLogManager.episode = 1
		StoryLogManager.leaf = 2
		var order := StoryLogManager.read_order.duplicate()
		seen.clear()
		for station in Lamps.FLAGS.size():
			GameManager.set_story_flag(Lamps.FLAGS[station], station < [0, 1, 5, 5][step])
		village = await _visit()
		var answer: String = village.get_node("ChildNpc").get_resolved_dialogue()
		_check((["借你", "山口那盏灯", "全亮啦", "全亮啦"][step] in answer)
			and ("五条小路" in answer) == (step >= 2) and answer.count("\n") <= 1,
			"the child counts the actual lamps, separate from drawing all five trails")
		var page := StoryLogManager.get_entry("firelight_home")
		_check(not village.has_node("HUD/Echo") and "firelight_home" not in seen, "the return visit is quiet")
		_check(StoryLogManager.read_order == order and page.get("origin") == first.get("origin"), "page 70 stays in its original slot")
		_check("三块铜牌" in page.body and ("五张纸" in page.body) == (step >= 1) and ("手套" in page.body) == (step >= 2)
			and page.body.count("\n") == mini(3,step+1), "new collections add their paragraphs exactly once")
		var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.SAVE_PATH)).story_log
		_check(saved.entries.firelight_home.body == page.body and saved.bookmark == "lockkeeper_first_archive"
			and saved.episode == 1 and saved.leaf == 2, "the updated body and the existing reading position survive saving")
		_check(not saved.entries.has("home_negatives"), "the village cannot press the cabin shutter")
		_leave(village)
	StoryLogManager.entry_read.disconnect(watch)

func _check_lesson_rewards() -> void:
	const Marks := preload("res://scripts/systems/HiddenCache.gd")
	# Completing the keeper records may still be showing the oath earned above.
	while NotificationManager.is_busy():
		await get_tree().process_frame
	var toast = NotificationManager._notification_instance
	var bonuses: Array[String] = []
	var titles: Array[String] = []
	var remember := func():
		if toast.visible:
			titles.append(toast.item_name_label.text)
			bonuses.append(toast.effect_label.text if toast.effect_label.visible else "")
	toast.visibility_changed.connect(remember)
	var gold := GameManager.gold
	for id in Marks._TRAIL_CACHE_IDS:
		GameManager.set_story_flag(id, false)
	for i in [4, 1, 0, 3, 2]:
		var cache = preload("res://scenes/systems/HiddenCache.tscn").instantiate()
		cache.cache_id = Marks._TRAIL_CACHE_IDS[i]
		cache.gold_reward = 0
		add_child(cache)
		cache._open_cache()
		cache._open_cache()
		cache.free()
	while NotificationManager.is_busy():
		await get_tree().process_frame
	toast.visibility_changed.disconnect(remember)
	_check(titles == ["路标 1/5", "暖帽绒  ·  路标 2/5", "松脂蜡  ·  路标 3/5", "路标 4/5", "暖帽绒  ·  路标 5/5"],
		"the queued title remembers the fragment count at pickup, even on a reversed trail: %s" % [titles])
	_check(bonuses == ["", "", "刹车蓄势 +0.15 秒", "", "晨曦发色"],
		"only the third and fifth finds in pickup order carry a bonus: %s" % [bonuses])
	_check(GameManager.gold == gold + 180 and GameManager.has_story_flag("heroine_blonde_skin_unlocked"), "pay the fifth find once")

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

func _check_gorge_tablet(map) -> void:
	var rider = map.get_node("Player")
	var tablet = map.get_node("StorySteleGlacierPass")
	var signpost = map.get_node("RepairFirstLockRouteMarker")
	Input.action_press("brake")
	rider.travel_rescue_passage(Vector2(5042, 695))
	for i in 21:
		await get_tree().physics_frame
	_check(rider.is_on_floor() and InteractionFocus.focused == signpost, "the upper rim offers the sign")
	_check(not tablet.can_focus(), "the glacier tablet is below the rider's snow shelf")
	# Keep this check independent of the partial village homecoming test.
	var was_visible: bool = signpost.visible
	signpost.hide()
	for i in 8:
		await get_tree().physics_frame
	_check(tablet.is_unread(), "passing the rim leaves the tablet unread")
	_check(InteractionFocus.focused != tablet and InteractionFocus._nearest_target(rider, true) != tablet,
			"neither the caption nor a second press reaches through the rim")
	signpost.visible = was_visible
	rider.travel_rescue_passage(Vector2(4960, 761))
	for i in 21:
		await get_tree().physics_frame
	_check(rider.is_on_floor() and InteractionFocus.focused == tablet
			and InteractionFocus._nearest_target(rider, true) == tablet, "the lower route offers its inscription")
	Input.action_release("brake")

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
	var damage: Array = []
	var remember := func(h: int, _maximum: int):
		# Capture the approach speed before knockback. The uphill pitch
		# can slow a collision even if the rider never applies the brake.
		var speed := smoothstep(p.walk_speed, p.max_ski_speed, absf(p.velocity.x))
		var expected := {"巡兵碰撞": 20 + roundi(8 * speed), "松塔兽 · 卷雪": 16}
		damage.append([p.position.x, p._last_damage_source, hp - h, expected.get(p._last_damage_source)])
	GameManager.hp_changed.connect(remember)
	await _slide_to(map, 7840)
	GameManager.hp_changed.disconnect(remember)
	# At the new uphill station the roller can finish its windup first.
	# Both an impact and a roll are valid, but never both on one pass.
	_check(damage.size() == 1 and damage[0][0] > 7150 and damage[0][3] == damage[0][2],
			"one unbraked hit on the uphill pitch, clear of the bridge landing: " + str(damage))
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
	const Pack := preload("res://scripts/systems/TrailPack.gd")
	_check("viaduct_last_mailbag" in Pack.contents(), "the mailbag goes into the pack on the bridge")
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
	_check("viaduct_last_mailbag" not in Pack.contents() and "viaduct_last_mailbag" in Pack.Finds.collected(),
		"the delivered bag leaves the pack but remains in the collection")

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
