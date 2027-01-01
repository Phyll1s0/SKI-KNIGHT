extends "res://tests/RidgeRide.gd"

const Local := preload("res://scripts/patrol/MailTrain.gd")
const Return := preload("res://scripts/patrol/ReturnTrain.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	GameManager.add_gold(18)
	var issued := 0
	for chapter in ["ForestPost", "WindAbbey", "ChimeFault", "MoonTraverse"]:
		await _load_hill(chapter)
		for id in Local.LINES:
			if not _map.book.routes.has(id):
				continue
			var train := await _board(id)
			if id == "siding":
				await _leap(train, 0, 0)
				_expect(not train._complete and Return.price() == 6, "two landings on one roof earn one stamp")
			for i in range(1, train._bags.size()):
				await _leap(train, i, train._way)
			issued += 1
			var saved := SaveSystem.read_slot(SaveSystem.active_slot)
			_expect(train._complete and saved.story_flags.get(Local.STAMP + id, false), "stamp saved " + id)
			_expect(Return.price() == maxi(0, 6 - 2 * issued), "only distinct routes reduce the fare")
			if id in ["siding", "last_cart", "ring_seat"]:
				await _leap(train, train._bags.size() - 2, -train._way)
			if issued in [1, 2, 3]:
				await _home(Return.price())
		await _leave_hill()
		SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	_expect(issued == Local.LINES.size() and Return.price() == 0, "all lines and a free trip after reload")
	await _load_hill("ForestPost")
	GameManager.set_story_flag(Gifts.WHEEL.part)
	GameManager.set_story_flag(Gifts.WHEEL.service)
	EquipmentManager.equip(Gifts.WHEEL.slot)
	var train := await _board("siding")
	await _frames(85)
	_expect(train._distance < 2 and not train._bags[0].visible, "braced helmet holds a previously stamped coach")
	Input.action_release("brake")
	await _frames(39)
	_expect(train._distance > 60, "release brake to leave")
	await _home(0)
	await _leave_hill()
	for issue in failures:
		push_error(issue)
	if failures.is_empty():
		print("MAIL_TRAIN_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _board(id: String) -> Local:
	var x: float = Local.LINES[id][0].x
	await _arrive(id, x)
	var train: Local = _map.active.get_node("MailTrain")
	Input.action_press("brake")
	if id in ["long_wick", "red_card", "ring_seat"]:
		for deck in _room.decks:
			var rail: PackedVector2Array = deck.surface
			if x >= rail[0].x and x <= rail[-1].x:
				_rider.travel_rescue_passage(_room.origin + Land.foot(rail, x) + Vector2.UP * 28)
				await _frames(16)
				break
	Input.action_press("jump")
	await _frames(3)
	await _touch(train, 0)
	return train


func _leap(train: Local, roof: int, way: int) -> void:
	if way:
		Input.action_press("move_right" if way > 0 else "move_left")
	Input.action_press("jump")
	await _frames(1)
	Input.action_release("brake")
	await _frames(3)
	await _touch(train, roof)


func _touch(train: Local, roof: int) -> void:
	for tick in 120:
		if _rider.is_on_floor():
			break
		await get_tree().physics_frame
	_release()
	Input.action_press("brake")
	await _frames(3)
	var start := _foot() - train._cars[roof].position
	await _frames(68)
	var end := _foot() - train._cars[roof].position
	_expect(train._last == roof and train._taken[roof] and absf(end.x - start.x) < 24.0
			and _rider.hp == GameManager.player_max_hp, "%s hold car %d: %s" % [_room.id, roof, end])


func _home(fare: int) -> void:
	var home: Dictionary = _map.book.routes[_map.book.first]
	var scene: String = _map.scene_file_path
	GameManager.discover_room(scene, home.id)
	GameManager.chart_ground(scene, home.id, home.origin + home.return_train + Vector2.UP * 24)
	await _arrive("red_intake", Return.SIDINGS.red_intake)
	Input.action_press("brake")
	await _frames(10)
	var wallet := GameManager.gold
	_press_interact()
	await _frames(9)
	var expected := "免票" if fare == 0 else "%d 金" % fare
	_expect(InteractionFocus.caption.text.contains(expected) and GameManager.gold == wallet, "quote " + expected)
	_press_interact()
	await _frames(192)
	var saved := SaveSystem.read_slot(SaveSystem.active_slot)
	_expect(GameManager.gold == wallet - fare and saved.gold == GameManager.gold
			and _map.active.route.id == home.id and not _rider.is_traversing_depth(), "pay once " + expected)
