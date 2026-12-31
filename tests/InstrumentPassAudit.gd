extends "res://tests/FirstAscentAudit.gd"

# Start separately on either bank to check discovery. Once both ends have
# been inspected, only normal interactions carry the skier to the peer.
func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	await _pair("ForestPost", "short_rise", "night_green", "night_baton")
	await _pair("RimeWorks", "reflected_dam", "blue_pump", "rill_race")
	await _pair("WindAbbey", "paper_wing", "sky_stair", "rescue_kite")
	await _pair("MoonTraverse", "mercury_bowl", "morning_glass", "waxing_dial")
	await _pair("MoonTraverse", "sidereal_stair", "two_meridians", "waxing_dial")
	await _pair("MoonTraverse", "red_angle", "blue_rise", "old_summit")
	for problem in failures:
		push_error(problem)
	if failures.is_empty():
		print("INSTRUMENT_PASS_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _pair(area: String, a: String, b: String, errand: String) -> void:
	var world: Node = load("res://scenes/maps/%s.tscn" % area).instantiate()
	world.area_title = ""
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	rider = world.get_node("Player")
	for id in [b, a]:
		var room: Dictionary = world.book.routes[id]
		var port: Dictionary = room.ports.filter(func(p): return p.has("instrument")).front()
		rider.travel_rescue_passage(room.origin + port.place + Vector2.UP * 26)
		world._refresh_room_membership()
		await _frames(9)
		var gate = world.active.gates[port.target]
		_expect(rider.is_on_floor() and gate.locked() and not gate.can_focus(), id + " premature passage")
		_expect(not gate.reflected.enabled, id + " premature light")
	var outbound = world.active.gates[b]
	GameManager.set_story_flag(outbound.unlock_flag)
	if a == "reflected_dam":
		# Only the approach is staged. The untrained rider still needs
		# enough snow to brake after the raceway, before the far lip.
		var race := preload("res://tests/PatrolRider.gd").new()
		race.attach(self, false)
		var dam: Dictionary = world.active.route
		var wheel := preload("res://scripts/patrol/Relief.gd").foot(dam.ground, 10546)
		rider.travel_rescue_passage(dam.origin + wheel + Vector2.UP * 25)
		_hold([KEY_S])
		await _frames(15)
		await _hop(KEY_D, 49)
		await race.coast(outbound.position.x)
		_expect(not race.failed and outbound.can_focus() and not rider._on_ice_surface, "overshot spring")
	_hold([KEY_S])
	await _frames(12)
	for dest in [b, a]:
		if not world.active.gates.has(dest):
			failures.append("did not cross to " + dest)
			break
		var door = world.active.gates[dest]
		_expect(door.can_focus() and door.reflected.enabled and InteractionFocus.focused == door,
				"unreachable " + dest)
		var landing: Vector2 = door.connection.peer
		await _tap(KEY_F)
		_hold([KEY_S])
		await _frames(99)
		var foot := rider.global_position + Vector2.DOWN * 24
		_expect(world.active.route.id == dest and rider.is_on_floor() and foot.distance_to(landing) < 20,
				"missed " + dest + " by " + str(foot - landing))
		_expect(not GameManager.has_story_flag(errand) and not StoryLogManager.is_read(errand),
				"pass awarded " + errand)
	if area == "RimeWorks":
		await _clock_turn(world)
	_hold([])
	get_tree().current_scene = self
	world.queue_free()
	await _frames(15)


# The short return from high tide bypasses the assembly bench.
func _clock_turn(world: Node) -> void:
	var tide: Dictionary = world.book.routes.high_tide
	var port: Dictionary = tide.ports.filter(func(p): return p.target == "hour_house").front()
	for flag in ["fast_catch", "slow_catch"]:
		GameManager.set_story_flag(flag)
	rider.travel_rescue_passage(tide.origin + port.place + Vector2.UP * 26)
	world._refresh_room_membership()
	await _frames(18)
	_expect(InteractionFocus.focused == world.active.gates.hour_house, "high tide shortcut")
	await _tap(KEY_F)
	_hold([KEY_S])
	await _frames(99)
	if world.active.route.id != "hour_house":
		failures.append("missed the dial return")
		return
	var dial = world.active.marks.tidal_clock
	rider.travel_rescue_passage(dial.global_position + Vector2.UP * 25)
	await _frames(18)
	_expect(InteractionFocus.focused == dial and dial.main.drive == Vector2.ONE
		and InteractionFocus.caption.text == "察看", "two moving hands before the dial is assembled")
	await _tap(KEY_F)
	await _frames(8)
	var cue := InteractionFocus.caption.text
	_expect("满潮口" in cue and "半潮钟盘" not in cue and not GameManager.can_mark("RimeWorks", "tide_face"),
		"refer back to the charted approach, not the hidden dial " + cue)
	_expect(not GameManager.has_story_flag("tidal_clock") and not GameManager.has_story_flag("clock_hour"),
		"inspection completed the clock")
	GameManager.discover_room(world.scene_file_path, "tide_face")
	GameManager.chart_ground(world.scene_file_path, "tide_face", world.book.routes.tide_face.origin)
	await _tap(KEY_F)
	await _frames(8)
	_expect("半潮钟盘" in InteractionFocus.caption.text, "revisit the known clock face")
	GameManager.set_story_flag("clock_hour")
	await _frames(8)
	_expect(InteractionFocus.caption.text == "调钟", "old return cue after assembly")
	for flag in ["fast_catch", "slow_catch", "clock_hour"]:
		GameManager.set_story_flag(flag, false)
