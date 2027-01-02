extends "res://tests/HomecomingAudit.gd"

# A third complete new-slot run, including both early optional duels.
# No scene shortcuts or stat changes: the only actions are keyboard events.
func _run() -> void:
	pad = false
	await super._run()

func _approach_glacier() -> bool:
	var bell := false
	var jumps := [3200, 4160]
	for frame in 950:
		var x := rider.position.x
		if x >= 4350: break
		if x > 2352 and not bell:
			bell = true
			_hold([KEY_D, KEY_J])
		elif not jumps.is_empty() and x >= jumps[0] and rider.is_on_floor():
			jumps.pop_front()
			await _hop(KEY_D, 19)
			continue
		else:
			_hold([KEY_D])
		await _frames(1)
	_expect(GameManager.has_story_flag("training_snowflow_strike_complete"), "a moving slash rings the bell")
	_expect(rider.position.y < 550, "the pass lip leads to the courier above the gorge")
	if not await _skirmish("BellCourier"): return false
	_expect(GameManager.player_hp == GameManager.player_max_hp, "a late jump evades the returning wave")
	if not await _cross_pass("GlacierMaze", [LOW_ROAD_JUMPS[-1]]): return false
	await _rest(250)
	await _stop_at(320)
	await _hop(KEY_D, 24)
	await _stop_at(620)
	await _stop_at(1455)
	await _tap(KEY_F)
	await _frames(95)
	_expect(GameManager.has_story_flag("glacier_weighbridge_lowered"), "weigh pan latches the deck")
	if not await _guarded_gallery(): return false
	await _tap(KEY_F)
	await _frames(10)
	_expect(GameManager.has_story_flag("hidden_cache_glacier_lock"), "the upper cache is reachable at full health")
	return true

func _cross_highlands() -> void:
	var exposure := _watch_weather()
	await _stop_at(809)
	await _tap(KEY_SPACE)
	await _frames(106)
	await _stop_at(719)
	await _tap(KEY_F)
	await _frames(24)
	_expect(GameManager.has_story_flag("hidden_cache_watchtower"), "watchtower cache from the updraft")
	await _stop_at(877)
	await _hop(KEY_D, 26)
	await _stop_at(2290)
	await _hop(KEY_D, 29)
	await _stop_at(2790)
	await _stop_at(3005)
	_expect(rider.position.y<300,"stay above the saddle")
	_check_weather(exposure,21)

func _cross_cave() -> void:
	await _stop_at(855)
	_hold([KEY_D])
	for step in 100:
		if rider.position.x >= 885 and not rider.is_on_floor(): break
		await _frames(1)
	await _stop_at(470)
	_expect(GameManager.current_room_id == "spillway_turn", "west drop lands in the spillway")
	await _stop_at(1700)
	_expect(GameManager.current_room_id == "buried_river", "lower trail leads under the shaft")
	await _stop_at(2136)
	for step in 850:
		if rider.is_on_floor() and rider.position.y <= 1032: break
		await _frames(1)
	_expect(rider.position.y <= 1032, "walk-on hoist returns to the bridge")
	await _hop(KEY_A, 22)
	await _stop_at(2050)
	await _hop(KEY_D, 24)
	await _stop_at(2450)
	await _stop_at(3442)
	_expect(rider.position.y < 780 and not GameManager.has_story_flag("ice_cave_drum_coupled"),
		"the river rejoins camp without the east drum")
