extends "res://tests/HomecomingAudit.gd"

# Full new-slot keyboard run with two detours before their lockkeepers.
func _run() -> void:
	pad = false
	miss_vane = true
	await super._run()
	if failures.is_empty(): print("PASS_EXTENSION_AUDIT_OK")

func _check_hidden(ground: String, upper: String) -> void:
	var map := get_tree().current_scene
	var survey = map.get_node("HUD/Minimap")._survey
	_expect(survey.runs.has(ground) and survey.runs.has(upper), "both levels are mapped at " + ground)
	_expect(GameManager.current_room_id == ground and not GameManager.is_room_discovered(map.scene_file_path, upper),
		"the lower path should not reveal " + upper)

func _trace_loop(home: String, lower: String, upper: String) -> void:
	var atlas := get_tree().current_scene.get_node("HUD/Minimap").full_map as FullMap
	await _tap(KEY_M)
	_expect(atlas.is_open() and atlas.get_selected_room_id() == home, "return to " + home)
	_expect(atlas._nearby.visible and atlas._nearby.has_records, "current route and records at " + home)
	for page in 2:
		if not atlas._nearby.visible: break
		await _tap(KEY_PAGEDOWN)
	_expect(atlas._screen.visible, "open the surveyed fork at " + home)
	for pick in [[KEY_RIGHT,lower], [KEY_UP,upper], [KEY_LEFT,home]]:
		await _tap(pick[0])
		_expect(atlas.get_selected_room_id() == pick[1], "select " + pick[1] + " from the mapped fork")
	await _tap(KEY_M)
	_expect(not atlas.is_open() and not get_tree().paused, "close chart after " + upper)

func _reach_wind_spur() -> void:
	if not OS.get_cmdline_user_args().has("relay"):
		await super._reach_wind_spur()
		return
	var map := rider.get_parent()
	var lake := map.get_node("SurveyLake")
	await _stop_at(5460)
	await _tap(KEY_F)
	await _stop_at(7520)
	await _tap(KEY_F)
	await _stop_at(7880)
	_expect(rider.position.y > 700 and lake.has_node("GaugeDraft"), "servicing both stations exposes the lake draft")
	await _tap(KEY_SPACE)
	await _frames(108)
	_expect(rider.is_on_floor() and rider.position.y < 510, "the short jump lands on the western lip: " + str(rider.position))
	await _stop_at(8330)
	await _tap(KEY_F)
	_expect(GameManager.has_story_flag("highland_wind_trace"), "the west ascent reaches the broken gauge")
	_expect(not map._is_cold_exposed(rider.position), "the short lee protects the reading stop")
	await _stop_at(8520)
	_hold([KEY_D, KEY_SPACE])
	await _frames(31)
	await _stop_at(8750)
	await _clear(lake.get_node("DriftCaliper"), KEY_D)
	await _stop_at(9484)
	_expect(GameManager.current_room_id == "wind_spur" and not map.get_node("PortalToIceCave")._is_unlocked(),
		"the western ascent rejoins the flag run without opening the keeper gate")

func _cross_highlands() -> void:
	if OS.get_cmdline_user_args().has("relay"):
		await _stop_at(1080)
		await _tap(KEY_F)
		_expect(GameManager.has_story_flag("highland_wind_vane_calibrated") and not rider.get_parent().has_node("SurveyLake/GaugeDraft"),
			"the watchtower alone cannot turn the lake draft")
		await super._cross_highlands()
		return
	var map := get_tree().current_scene
	var lake := map.get_node("SurveyLake")
	var first = lake.get_node("ShoreReel")
	var second = lake.get_node("ReedReel")
	await _stop_at(3038)
	var sleeping: float = first.clock
	await _stop_at(5460)
	_expect(first.clock == sleeping, "distant reels rest while traversing the west basin")
	await _tap(KEY_F)
	await _stop_at(7790)
	_expect(first.clock > sleeping and not first.struck, "patrol wakes before the shore comes into view")
	var exposure := _watch_weather()
	await _clear(first, KEY_D)
	_expect(second.beat == second.Beat.PATROL, "only the near reel engages")
	await _clear(second, KEY_D)
	# A first-time rider is likely to hold right until the shore runs out.
	_hold([KEY_D])
	await _frames(132)
	_expect(rider.is_on_floor() and lake.get_node("EastDraft").overlaps_body(rider),
		"the shore stops both skis inside the updraft without a precision brake")
	_check_hidden("east_lee", "wind_spur")
	await _tap(KEY_SPACE)
	_hold([KEY_S])
	await _frames(65)
	_expect(rider.is_on_floor() and rider.position.y > 870 and GameManager.current_room_id == "east_lee",
		"brake releases the draft without changing rooms")
	await _tap(KEY_SPACE)
	for i in 75:
		if rider.position.y < 456: break
		await _frames(1)
	_expect(GameManager.current_room_id == "wind_spur", "short jump catches the draft")
	await _clear(lake.get_node("DriftCaliper"), KEY_A)
	await _stop_at(8745)
	_hold([KEY_SPACE, KEY_A])
	await _frames(32)
	await _stop_at(8330)
	_check_weather(exposure,18)
	await _tap(KEY_F)
	_expect(GameManager.has_story_flag("highland_wind_trace") and not StoryLogManager.is_read("under_lake_signal"),
		"one half of the signal does not reveal the solution")
	_expect(not map.get_node("PortalToIceCave")._is_unlocked(), "east shore cannot bypass the guardian")
	await _stop_at(7800)
	await _trace_loop("gauge_station", "east_lee", "wind_spur")
	await _stop_at(7443)
	await _tap(KEY_F)
	_hold([KEY_S])
	for i in 650:
		if rider.position.y < 410 and rider.is_on_floor(): break
		await _frames(1)
	await _stop_at(6380)
	_expect(GameManager.current_room_id == "gauge_traverse", "the original hoist and return ridge still work")
	await _stop_at(4400)
	await super._cross_highlands()

func _reach_drumhouse() -> void:
	if OS.get_cmdline_user_args().has("relay"):
		await _stop_at(750)
		await _tap(KEY_F)
		var before := GameManager.player_hp
		await _stop_at(890)
		_expect(rider.position.y > 990 and GameManager.player_hp == before, "the intake catches the missed jump without fall damage")
		await _clear(rider.get_parent().get_node("TunnelMiner"), KEY_D)
	await super._reach_drumhouse()
	var map := get_tree().current_scene
	var foundry := map.get_node("ChainFoundry")
	var press = map.get_node("VaultPress")
	var skip = foundry.get_node("ChimeSkip")
	_expect(not skip.is_active() and not skip._spill.enabled, "the west lift needs the original east crossing")
	var sleeping: float = press.clock
	await _clear(foundry.get_node("IntakeBell"), KEY_D)
	await _clear(foundry.get_node("DieShell"), KEY_D)
	await _stop_at(6470)
	_expect(not GameManager.is_room_discovered(map.scene_file_path, "stamp_walk"),
		"clearing the shell on the lower floor does not reveal the loading rack")
	await _tap(KEY_F)
	var hp := GameManager.player_hp
	await _stop_at(8276)
	_check_hidden("bell_hollow", "echo_vault")
	_expect(press.clock > sleeping and press.state == press.Beat.IDLE, "press wakes without targeting the lower path")
	_expect(GameManager.player_hp == hp, "keep moving to slip past the listener")
	var car := foundry.get_node("EchoHoist") as Node2D
	if OS.get_cmdline_user_args().has("relay"):
		await _frames(12)
		_expect(map._relay_light().w > 0.5, "the entrance lantern picks out the hoist when braking")
	await _ride(car, true)
	await _ride(car, false)
	await _ride(car, true)
	await _stop_at(8400)
	for i in 300:
		if car.position.y > 1693.9: break
		await _frames(1)
	_expect(car.position.y > 1693.9 and rider.position.y > 1600 and not rider._is_dead,
		"a missed landing calls the hoist back")
	await _stop_at(8276)
	await _ride(car, true)
	hp = GameManager.player_hp
	await _wait_for_press()
	await _stop_at(6880)
	_expect(GameManager.current_room_id == "echo_vault" and GameManager.player_hp == hp,
		"vault the ground echo and cross during recovery")
	await _tap(KEY_F)
	_expect(GameManager.has_story_flag("foundry_return_chime") and StoryLogManager.is_read("under_lake_signal"),
		"two keepsakes tell one story")
	var saved = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.SAVE_PATH))
	_expect(saved.story_flags.get("highland_wind_trace", false) and saved.story_flags.get("foundry_return_chime", false),
		"both objects survive the autosave")
	_expect(not map.get_node("PortalToPeak")._is_unlocked(), "the mine is not a way around the giant")
	_expect(skip.is_active() and skip._spill.enabled, "recovering the chime relights the west skip")
	await _stop_at(6540)
	for landing in [1646, 1356, 1646]:
		for tick in 320:
			if absf(skip.position.y - landing) < 0.1: break
			await _frames(1)
		_expect(absf(skip.position.y-landing)<1 and absf(rider.position.y+34-landing)<5 and rider.is_on_floor(),
			"ride the west shortcut through both landings: %s at %s" % [rider.position, skip.position])
	await _stop_at(6525)
	await _trace_loop("die_bed", "bell_hollow", "echo_vault")
	await _tap(KEY_F)
	var crossing_hp := GameManager.player_hp
	await _clear(foundry.get_node("Bell"), KEY_A)
	await _stop_at(4400)
	_expect(GameManager.player_hp == crossing_hp, "clear the bell and land on the west service walk")
	await _clear(foundry.get_node("IntakeBell"), KEY_A)
	await _stop_at(3286)

func _wait_for_press() -> void:
	await _stop_at(7660)
	var press = rider.get_parent().get_node("VaultPress")
	var jumped := false
	for tick in 199:
		if not jumped and press.state == press.Beat.JAM and press.age >= 0.08:
			_expect(press._banks.size() == 2 and press._banks[1].size() >= 18, "the echo follows the bridge")
			jumped = true
			await _tap(KEY_SPACE)
			_hold([KEY_S])
		if press.state == press.Beat.WINCH and press.age >= 0.20:
			_expect(jumped or GameManager.has_story_flag("ice_cave_blue_lantern_relit"), "avoid the echo or interrupt the crank")
			return
		await _frames(1)
	_fail("foundry crank did not release")

func _ride(car: Node2D, up: bool) -> void:
	var arrival := 1260.0 if up else 1694.0
	_hold([KEY_S])
	for i in 345:
		if absf(car.position.y - arrival) < 0.1: break
		await _frames(1)
	_expect(rider.is_on_floor() and absf(rider.position.y + 34 - car.position.y) < 4 and
		absf(car.position.y - arrival) < 1, "cable car carries rider in both directions")
