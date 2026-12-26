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
	_expect(StoryLogManager.read_entries.is_empty() and StoryLogManager.read_order.is_empty(), "no story pages")
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("SNOW_IMPRINT_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)
