extends "res://tests/SkiGripAudit.gd"

# Reuse the real ski contact fixture, but here the page must come from
# riding the patch. No direct calls to record_terrain in this journey.
func _run() -> void:
	hill = Hill.new()
	hill.position = ORIGIN
	add_child(hill)
	hill.set_process(false)
	hill.ground = bed
	hill.add_child(Hill.snowline(PackedVector2Array([bed[0], bed[1], Vector2(3400, 600), Vector2(0, 600)])))
	ski = Player.instantiate()
	hill.add_child(ski)
	hill.rider = ski
	GameManager.current_room_name = "靴印岬"
	StoryLogManager.reset()
	var book = StoryLogManager.snow_notes
	var ice := Patch.place(hill, ski, bed, 1700, 1230, Patch.ICE)
	ski.travel_rescue_passage(ORIGIN + Vector2(1610, 376))
	await _frames(60)
	_expect(book.pages.is_empty(), "standing still uncovers no ice")
	var upper := PackedVector2Array([Vector2(0, 192), Vector2(3400, 192)])
	var high := Patch.place(hill, ski, upper, 1700, 1000, Patch.TRACK)
	await _first_skid()
	await _approach(1)
	Input.action_press("brake")
	await _frames(20)
	Input.action_release("brake")
	_expect(book.pages.keys() == ["ice"] and book.pages.ice.first == "missed_stop",
			"only the bearing surface writes a first impression")
	high.free()
	GameManager.current_room_name = "旧码头"
	for skill in [SkillManager.Skill.PARALLEL_SKIING, SkillManager.Skill.CARVING]:
		SkillManager.unlock(skill)
		if skill == SkillManager.Skill.PARALLEL_SKIING:
			await _edge_stop()
		await _approach(-1)
		Input.action_press("brake")
		await _frames(52)
		Input.action_release("brake")
	_expect(book.pages.ice.site == "靴印岬" and book.pages.ice.events == ["parallel_stop", "carve_stop"],
			"new stops annotate the old location")
	ice.free()
	var bank := Patch.place(hill, ski, bed, 1700, 660, Patch.POWDER)
	await _approach(1)
	await _frames(16)
	_expect(book.pages.powder.first.is_empty(), "riding through a drift is not a fall")
	ski.travel_rescue_passage(ORIGIN + Vector2(1700, 263))
	await _frames(90)
	_expect(ski.is_on_floor() and ski.velocity.x == 0, "a quiet landing before braking")
	Input.action_press("brake")
	await _frames(3)
	Input.action_release("brake")
	_expect(book.pages.powder.events.is_empty(), "braking after rest cannot claim a powder landing")
	ski.travel_rescue_passage(ORIGIN + Vector2(1700, 263))
	Input.action_press("brake")
	await _frames(58)
	Input.action_release("brake")
	_expect(book.pages.powder.events == ["soft_stop"], "a landing in deep powder")
	bank.free()
	var trough := Patch.place(hill, ski, bed, 1700, 462, Patch.SLUSH)
	EquipmentManager.equip(EquipmentManager.Slot.SUIT)
	GameManager.set_story_flag("refit_lining_1")
	await _approach(1)
	ski.velocity.x = 550
	Input.action_press("move_right")
	await _frames(57)
	Input.action_release("move_right")
	_expect(book.pages.slush.events == ["dry_exit"], "exiting wet snow with a lining")
	trough.free()
	await _track_hollow()
	var lip := Wake.fit(hill, ski, bed, 1700, Wake.SPRING, 1.0, false)
	lip.mark_takeoff()
	await _approach(1)
	await _frames(22)
	_expect(not book.pages.has("wind"), "passing grass is not a wind-assisted takeoff")
	await _approach(1)
	Input.action_press("jump")
	await _frames(7)
	Input.action_release("jump")
	_expect(book.pages.has("wind"), "jump into the wind")
	lip.free()
	await _wind_order()
	await _ice_bridge()
	_expect(StoryLogManager.read_entries.is_empty() and StoryLogManager.read_order.is_empty(), "no story pages")
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("SNOW_IMPRINT_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _first_skid() -> void:
	var book = StoryLogManager.snow_notes
	await _approach(1)
	await _frames(15)
	_expect(book.pages.ice.first.is_empty(), "neutral impression before trying to stop")
	Input.action_press("brake")
	await _frames(2)
	Input.action_release("brake")
	_expect(book.pages.ice.first == "missed_stop", "first skid just after discovery on the same ice")
	StoryLogManager.reset()
	await _approach(1)
	Input.action_press("brake")
	await _frames(2)
	Input.action_release("brake")
	await _frames(12)
	_expect(book.pages.ice.first == "missed_stop", "a brief first skid survives until discovery")
	StoryLogManager.reset()
	await _approach(1)
	await _frames(15)
	StoryLogManager.deserialize(StoryLogManager.serialize())
	Input.action_press("brake")
	await _frames(2)
	Input.action_release("brake")
	_expect(book.pages.ice.first.is_empty(), "restoring an identical page closes the first contact")
	StoryLogManager.reset()
	var other := Patch.place(hill, ski, bed, 2700, 600, Patch.ICE)
	await _approach(1)
	await _frames(118)
	_expect(ski._underfoot() == other, "reach a second strip in the same room")
	Input.action_press("brake")
	await _frames(4)
	Input.action_release("brake")
	_expect(book.pages.ice.first.is_empty(), "the second strip does not edit the first encounter")
	other.free()
	StoryLogManager.reset()


func _edge_stop() -> void:
	var page: Dictionary = StoryLogManager.snow_notes.pages.ice
	await _approach(1)
	ski.velocity.x = 81
	Input.action_press("brake")
	await _frames(7)
	_expect(ski.velocity.x > 0 and ski.velocity.x < 1 and page.events.is_empty(),
		"a fraction of a pixel per second is still sliding")
	Input.action_release("brake")
	await _approach(1)
	ski.velocity.x = 90
	Input.action_press("move_left")
	await _frames(12)
	Input.action_release("move_left")
	# Steering bottoms out at 72; passive drag still acts on the last few frames.
	_expect(ski.velocity.x > 69 and ski.velocity.x < 72 and page.events.is_empty(),
			"the parallel skid still coasts and earns no stop")
	Input.action_press("brake")
	await _frames(7)
	Input.action_release("brake")
	_expect(ski.velocity.x == 0 and page.events == ["parallel_stop"], "brake from the settled skid to rest")


func _track_hollow() -> void:
	var book = StoryLogManager.snow_notes
	GameManager.set_story_flag("refit_wax_1")
	var path := PackedVector2Array([Vector2(4600, 400), Vector2(5000, 480), Vector2(5250, 480),
		Vector2(5850, 365), Vector2(6200, 365)])
	var floor_line := path.duplicate()
	floor_line.append_array(PackedVector2Array([Vector2(6200, 700), Vector2(4600, 700)]))
	var ramp := Hill.snowline(floor_line)
	hill.add_child(ramp)
	var lower := Patch.place(hill, ski, path, 5350, 200, Patch.TRACK)
	var upper := Patch.place(hill, ski, path, 5620, 200, Patch.TRACK)
	ski.travel_rescue_passage(ORIGIN + Vector2(5220, 456))
	await _frames(6)
	ski.velocity.x = SPEED
	Input.action_press("move_right")
	await _frames(60)
	Input.action_release("move_right")
	_expect(ski.position.x > 5720 and book.pages.track.events.is_empty(),
		"two separate short ruts cannot add their climbs together")
	lower.free()
	upper.free()
	var track := Patch.place(hill, ski, path, 5400, 1600, Patch.TRACK)
	ski.travel_rescue_passage(ORIGIN + Vector2(4630, 382))
	await _frames(6)
	ski.velocity.x = SPEED
	Input.action_press("move_right")
	await _frames(110)
	Input.action_release("move_right")
	_expect(ski.is_on_floor() and ski.position.x > 5550 and book.pages.track.events == ["wax_climb"],
		"climbing out of a deep trough on the same long track earns a wax note")
	track.free()
	ramp.free()


func _wind_order() -> void:
	StoryLogManager.reset()
	SkillManager.unlock(SkillManager.Skill.BACK_FLIP)
	var book = StoryLogManager.snow_notes
	# Catch the wind partway up the jump. The shelf is 105 above takeoff,
	# but less than 70 above the point where the lift catches the skis.
	var lip := Wake.fit(hill, ski, bed, 1900, Wake.SPRING, 1.0, false)
	lip.mark_takeoff()
	var ledge := Hill.snowline(PackedVector2Array([Vector2(2010, 295), Vector2(3000, 295),
		Vector2(3000, 315), Vector2(2010, 315)]))
	hill.add_child(ledge)
	for early in [true, false]:
		await _approach(1)
		Input.action_press("jump")
		await _frames(4 if early else 20)
		Input.action_release("jump")
		await _frames(5 if early else 2)
		_expect(lip._caught != early, "the second jump starts on the intended side of the gust")
		Input.action_press("jump")
		await _frames(9)
		Input.action_release("jump")
		_expect(ski._double_jump_used and lip._caught != early and book.pages.has("wind") != early,
			"only a grounded launch can reach the lip; a second jump cannot fake it")
		await _frames(90)
		var height := 376 if early else 271
		_expect(ski.is_on_floor() and absf(ski.position.y - height) < 1, "only the assisted jump reaches the shelf")
		if early:
			_expect(not book.pages.has("wind"), "a second jump through the plume leaves no mark")
		else:
			_expect(book.pages.has("wind") and book.pages.wind.events == ["double_lift"],
				"only a second jump after catching the wind earns a high landing")
	lip.free()
	ledge.free()


func _ice_bridge() -> void:
	var bridge := Node2D.new()
	hill.add_child(bridge)
	preload("res://scripts/systems/BreakableIcePlatform.gd").bridge(bridge, Vector2(1440, 245), Vector2(1960, 245))
	GameManager.current_room_name = "侧碛长台"
	var book = StoryLogManager.snow_notes
	await _approach(1)
	await _frames(10)
	_expect(not book.pages.has("thin_ice"), "passing below a suspended bridge writes nothing")
	ski.travel_rescue_passage(ORIGIN + Vector2(1640, 170))
	await _frames(30)
	_expect(book.pages.has("thin_ice") and book.pages.thin_ice.first == "bridge",
		"pressure on the old bridge records a crack, not underwater bubbles")
	bridge.free()
