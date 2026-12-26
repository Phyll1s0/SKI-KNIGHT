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
	_hold([])
	get_tree().current_scene = self
	world.queue_free()
	await _frames(15)
