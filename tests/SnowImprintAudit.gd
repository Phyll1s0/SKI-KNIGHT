extends "res://tests/SkiGripAudit.gd"

const Bridge := preload("res://scripts/systems/BreakableIcePlatform.gd")
const IceSkin := preload("res://scripts/patrol/ThinIceSkin.gd")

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
	_survey_ice()
	var bridge := Node2D.new()
	hill.add_child(bridge)
	Bridge.bridge(bridge, Vector2(1440, 245), Vector2(1960, 245))
	GameManager.current_room_name = "侧碛长台"
	var book = StoryLogManager.snow_notes
	await _approach(1)
	await _frames(10)
	_expect(not book.pages.has("thin_ice"), "passing below a suspended bridge writes nothing")
	ski.travel_rescue_passage(ORIGIN + Vector2(1640, 170))
	await _frames(30)
	_expect(book.pages.has("thin_ice") and book.pages.thin_ice.first == "bridge",
		"pressure on the old bridge records a crack, not underwater bubbles")
	var pane: Bridge = bridge.get_child(2)
	var neighbor: Bridge = bridge.get_child(3)
	ski.travel_rescue_passage(ORIGIN + Vector2(1732, 170))
	for i in 35:
		await _frames(1)
		if pane._breaking:
			break
	var crack := pane.crack_b
	var x := crack.points[0].x
	var first := crack.points[-1].x - x
	_expect(crack.visible and absf(x - 32) < 16, "cracks start under the ski, not at midspan")
	await _frames(14)
	var next := crack.points[-1].x - x
	_expect(crack.visible and is_equal_approx(crack.points[0].x, x) and next > first,
		"pressure opens the crack from a fixed origin")
	await _frames(50)
	_expect(pane.collision.disabled and not pane.visual.visible and not crack.visible
		and not neighbor.collision.disabled and neighbor.visual.visible and not neighbor.crack_a.visible,
		"the break leaves the adjoining ice intact")
	await _frames(170)
	_expect(not pane.collision.disabled and pane.trigger.monitoring and pane.visual.visible
		and not crack.visible and not pane.crack_a.visible, "ice returns without old cracks")
	print("PANE_PRESS contact=", x, " reach=", first, " -> ", next)
	bridge.free()


func _survey_ice() -> void:
	const Bench := preload("res://scripts/systems/EastCirque.gd").BENCH
	_check_join(Bench[3], Bench[4], "cirque_moraine")
	var rime := preload("res://scripts/patrol/RimeBook.gd").new()
	# Match each ice sheet to both snow banks. Flood Lamp has two
	# distinct spans: the high line and a shorter switchback crossing.
	var ridges := ["rime_tail", "horsehead", "shingle", "flood_lamp", "standpipe", "head_gate",
			"wheel_loft", "spill_ice", "rime_flume", "vent_gorge", "loop_pool", "silt_mouth"]
	var folds := ["flood_lamp"]
	for room in rime.routes.values():
		for deck in room.decks:
			if room.id == "narrows" and deck.has("ferry"):
				var start: Vector2 = deck.ferry.west[-1]
				_check_pockets(room.origin + start, deck.ferry.island[0].x - start.x)
			if not deck.has("fracture"):
				continue
			var edge: PackedVector2Array = deck.surface
			_check_join(edge[0], edge[-1], room.id)
			if room.id == "rime_tail":
				print("PANE_HIGH ", room.id, " origin=", room.origin, " deck=", edge)
			var banks: Array = room.get("run", {}).get("banks", [])
			if banks.size() == 2 and edge[0] == banks[0][-1] and edge[-1] == banks[1][0]:
				_expect(room.id in ridges, "unexpected high crossing " + room.id)
				ridges.erase(room.id)
			else:
				var turn: Dictionary = room.get("switchback", {})
				_expect(room.id in folds and turn.get("glaze", false)
					and edge[0] == turn.far[-1] and edge[-1] == turn.near[0], "unseated ice " + room.id)
				folds.erase(room.id)
	_expect(ridges.is_empty() and folds.is_empty(), "missing ice spans: " + str(ridges + folds))


func _check_pockets(anchor: Vector2, width: float) -> void:
	var layout := IceSkin.pockets(anchor, width)
	var counts := PackedInt32Array()
	var sizes := PackedVector2Array()
	var centers := PackedFloat32Array()
	for pocket in layout:
		counts.append(pocket.bubbles.size())
		sizes.append(pocket.radii)
		centers.append(pocket.center.x)
	_expect(layout == IceSkin.pockets(anchor, width), "the same ice keeps its bubbles on return")
	_expect(counts.size() == 3 and counts[0] != counts[1] and counts[1] != counts[2]
		and counts[0] != counts[2] and sizes[0] != sizes[1] and sizes[1] != sizes[2]
		and not is_equal_approx(centers[1] - centers[0], centers[2] - centers[1]),
		"trapped air varies in count, shape and spacing")
	print("PANE_AIR width=", width, " centers=", centers, " radii=", sizes, " beads=", counts)


func _check_join(start: Vector2, finish: Vector2, site: String) -> void:
	var deck := Node2D.new()
	add_child(deck)
	Bridge.bridge(deck, start, finish)
	var a: Bridge = deck.get_child(0)
	var b: Bridge = deck.get_child(1)
	for pane: Bridge in deck.get_children():
		var face := pane.visual
		var box := pane.collision.shape.get_rect()
		var sensor := pane.trigger.get_child(0) as CollisionShape2D
		for pocket in pane._pockets:
			_expect(pocket.center.x > pocket.radii.x and pocket.center.x + pocket.radii.x < pane.span,
				site + " bubbles cannot hang over a broken joint")
		_expect(face.texture == IceSkin.GLASS and face.vertex_colors[0] == IceSkin.SURFACE
			and face.vertex_colors[-1] == IceSkin.DEPTH, site + " shares the thin ice palette")
		_expect(pane.collision.one_way_collision and face.polygon[0].is_equal_approx(box.position)
			and face.polygon[1].is_equal_approx(box.position + Vector2.RIGHT * box.size.x)
			and is_equal_approx(sensor.shape.get_rect().size.x, box.size.x + 4),
			site + " ice fits its one-way surface and sensor")
	_expect(a.visual.to_global(a.visual.polygon[0]).distance_to(start) < 0.01
		and b.visual.to_global(b.visual.polygon[1]).distance_to(finish) < 0.01
		and a.visual.to_global(a.visual.polygon[2]).distance_to(b.visual.to_global(b.visual.polygon[-1])) < 0.01
		and a.visual.uv[2].is_equal_approx(b.visual.uv[-1]), site + " continuous slope, belly and grain")
	deck.free()
