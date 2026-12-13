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
	if not await _cross_pass("GlacierMaze", [6630]): return false
	await _rest(250)
	await _stop_at(320)
	await _hop(KEY_D, 24)
	await _stop_at(620)
	await _stop_at(1455)
	await _tap(KEY_F)
	await _frames(95)
	_expect(GameManager.has_story_flag("glacier_weighbridge_lowered"), "weigh pan latches the deck")
	await _hop(KEY_A, 26)
	await _stop_at(1290)
	await _stop_at(1720)
	await _hop(KEY_D, 13)
	await _stop_at(1730)
	await _hop(KEY_A, 28)
	await _stop_at(1550)
	await _hop(KEY_D, 24)
	_hold([KEY_D])
	for step in 110:
		if rider.position.x > 1720 and rider.is_on_floor(): break
		await _frames(1)
	_expect(GameManager.current_room_id == "nightwatch_gallery", "clock, loft, then patrol gallery")
	await _stop_at(2080)
	_expect(GameManager.player_hp == GameManager.player_max_hp, "maintaining speed evades the gallery dive")
	if not await _skirmish("GlacierGuard"): return false
	var before := GameManager.player_hp
	await _stop_at(2315)
	await _hop(KEY_D, 26)
	_hold([KEY_D])
	for step in 160:
		if rider.position.x >= 2562 and rider.is_on_floor(): break
		await _frames(1)
	_expect(rider.position.y < 300 and rider.is_on_floor(), "clear the ice keel and land before the tower")
	await _hop(KEY_D, 26)
	await _stop_at(2802)
	_expect(rider.position.y < 230 and GameManager.player_hp == before, "a running jump clears the tower")
	_expect(not GameManager.is_room_discovered(get_tree().current_scene.scene_file_path, "sealed_ice_archive"),
		"crossing below the archive must not reveal it")
	await _hop(KEY_D, 26)
	await _stop_at(3005)
	await _tap(KEY_F)
	await _frames(10)
	_expect(GameManager.has_story_flag("hidden_cache_glacier_lock"), "the upper cache is reachable at full health")
	return true

func _hop(direction: Key, n: int) -> void:
	_hold([direction, KEY_SPACE])
	await _frames(n)

func _skirmish(actor: String) -> bool:
	var enemy = get_tree().current_scene.get_node(actor)
	var flag: String = enemy.victory_flag
	var last_hit := -50
	var first_hp := GameManager.player_hp
	var low := first_hp
	var evaded := false
	for i in 950:
		low = mini(low, GameManager.player_hp)
		if not is_instance_valid(rider) or rider._is_dead:
			_fail("lost to " + actor)
			return false
		if not is_instance_valid(enemy) or enemy._is_dead: break
		var gap := float(enemy.position.x - rider.position.x)
		var keys := [KEY_S]
		var toward := KEY_D if gap > 0 else KEY_A
		var away := KEY_A if gap > 0 else KEY_D
		var dx := absf(gap)
		if not rider.is_on_floor() and dx < 145 and rider.velocity.x * gap > 0 and absf(rider.velocity.x) > 46:
			keys = [away]
		elif dx < 77:
			keys = [away]
		elif gap * rider._facing < 0 or (dx > 105 and (rider.velocity.x * gap <= 0
				or rider.velocity.x * rider.velocity.x / 1700 < dx - 92)):
			keys = [toward]
		# At one blade's reach the second bell comes back late. Let it leave before jumping.
		var echo: bool = actor == "BellCourier" and enemy.enraged
		if (enemy.state == enemy.Beat.TELL and not echo and enemy.warning - enemy.age < 0.17
				or enemy.state == enemy.Beat.COMMIT and enemy.age < 0.33):
			keys = [KEY_S]
			keys.append(KEY_SPACE)
			evaded = true
		if absf(gap) < 118 and i - last_hit >= 20:
			last_hit = i
			keys.append(KEY_J)
		_hold(keys)
		await _frames(1)
	_hold([])
	await _frames(30)
	_expect(evaded and low == first_hp, "read and evade " + actor)
	_expect(GameManager.has_story_flag(flag), "won " + actor)
	var saved = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.SAVE_PATH))
	_expect(saved.story_flags.get(flag, false), "saved " + actor)
	return true

func _cross_highlands() -> void:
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
	_expect(rider.position.y < 300 and GameManager.player_hp >= GameManager.player_max_hp - 9,
		"stay above the saddle, with only cold damage on a clean line")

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
