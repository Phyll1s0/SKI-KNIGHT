extends "res://tests/RidgeRide.gd"

const Line := preload("res://scripts/patrol/WindTrain.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	var initial := SaveSystem.capture_progress().duplicate(true)
	await _load_hill("MoonTraverse")
	await _arrive("white_bow", Line.SPANS.white_bow[0])
	_expect(not _map.active.has_node("WindTrain"), "lower line before either rescue")
	await _leave_hill()
	await _load_hill("WindAbbey")
	for key in ["nunatak", "lee_quarry", "spun_walk", "kite_yard"]:
		await _ride(key, "cut")
		await _ride(key, "reverse")
		await _ride(key, "rolling")
		if key == "nunatak":
			_expect(not GameManager.has_story_flag(Line.SUN), "the ordinary crossing misses the high ring")
		await _ride(key, "wind")
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	_expect(GameManager.has_story_flag(Line.SUN), "crossing a ring survives a reload")
	await _load_hill("MoonTraverse")
	await _ride("white_bow", "rolling")
	GameManager.set_story_flag(Gifts.KITE.part)
	await _ride("white_bow", "wind")
	GameManager.set_story_flag(Gifts.KITE.service)
	await _ride("white_bow", "gift")
	await _leave_hill()
	SaveSystem.apply_progress(initial, true)
	GameManager.set_story_flag("rescue_kite")
	await _load_hill("MoonTraverse")
	await _ride("white_bow", "reverse")
	_expect(not GameManager.has_story_flag(Line.SUN), "rescuing the kite alone does not claim the ring")
	await _leave_hill()
	GameManager.set_story_flag("boss1_defeated")
	await _over_crest(4258, false)
	await _over_crest(3915, true)
	await _over_crest(7056, true)
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("WIND_TRAIN_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _over_crest(x: int, moving: bool) -> void:
	await _load_hill("BlizzardHighlands")
	var line: Line
	for child in _map.get_children():
		if child is Line:
			line = child
	var cliff := _map.get_node("LeeCrest")
	var crest: PackedVector2Array = cliff.global_transform * cliff.profile
	var bank: PackedVector2Array = _map.get_node("SurveyLake/FloorLake/Col").polygon.slice(0, -2)
	var ledge: PackedVector2Array = _map.get_node("SurveyLake/ShelfWest/Col").polygon.slice(0, 5)
	Input.action_press("brake")
	_rider.travel_rescue_passage(Land.foot(bank if x > 5300 else crest, x) + Vector2.UP * 27)
	var clear := true
	var shown := false
	for i in 220:
		await get_tree().physics_frame
		if i == 12 and moving:
			Input.action_release("brake")
			Input.action_press("move_right")
			_rider.velocity.x = 620
		if line._passing >= 1: break
		if not line.visible or line._dragon.modulate.a < 0.3: continue
		shown = true
		for segment in line._dragon._path:
			var at := line._dragon.to_global(segment)
			for edge in [crest, bank, ledge]:
				if at.x >= edge[0].x and at.x <= edge[-1].x and Land.foot(edge, at.x).y - at.y < 22:
					clear = false
	_expect(shown and clear, "tail and fins clear the snow at " + str(x))
	await _leave_hill()


func _ride(key: String, mode: String) -> void:
	var plan: Array = Line.SPANS[key]
	var start: float = plan[0]
	var end: Vector2 = plan[1]
	var way := int(signf(end.x - start))
	var forward := "move_right" if way > 0 else "move_left"
	var backward := "move_left" if way > 0 else "move_right"
	var label := key + " " + mode
	var rolling := mode == "rolling"
	await _arrive(key, start - way * (344 if rolling else 0))
	var line: Line = _map.active.get_node_or_null("WindTrain")
	_expect(line != null, label + " kite present")
	if not line:
		return
	if rolling:
		Input.action_press(forward)
		for i in 210:
			await get_tree().physics_frame
			if (_foot().x - start) * way > -46:
				break
		_expect(not line._held and _rider.is_on_floor(), label + " skiing under the line is free")
	else:
		Input.action_press("brake")
	Input.action_press("jump")
	await _frames(1)
	if mode in ["reverse", "cut"]:
		Input.action_release("brake")
	var travel := 0.0
	var trim := 0.0
	for i in 650:
		await get_tree().physics_frame
		travel = maxf(travel, line._travel)
		if i == 6 and mode == "cut":
			Input.action_release("jump")
		if i == 21:
			trim = line._trim
		if i == 86 and mode == "reverse":
			Input.action_press(backward)
		if _rider.is_on_floor():
			break
	_release()
	await _frames(2)
	_expect(not line._held and _rider.is_on_floor() and GameManager.player_hp == GameManager.player_max_hp,
			label + " safe landing at " + str(_foot()))
	if mode == "cut":
		_expect(travel == 0, label + " tap leaves the skier free")
	elif mode == "reverse":
		_expect(travel > 0.15 and travel < 0.55 and (_foot().x - end.x) * way < 0, label + " early exit")
	else:
		_expect(travel > 0.98 and absf(_foot().x - end.x) < 183 and absf(_foot().y - end.y) < 122,
				label + " arrive on the high path at " + str(_foot()))
		_expect(line._hit != rolling, label + " braking threads the high ring")
		if not rolling:
			_expect((trim > 0.63) == (mode == "gift"), label + " winding needs both parts of the parcel")
