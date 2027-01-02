extends "res://tests/RidgeRide.gd"

const Chest := preload("res://scripts/patrol/TrailCoffer.gd")


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	await _load_hill("RimeWorks")
	await _interact()
	await _leave_hill()
	await _load_hill("MoonTraverse")
	await _reset()
	await _sweep(-1, 164)
	await _leave_hill()
	await _load_hill("ForestPost")
	await _arrive("lantern_room", 505)
	await _sweep(1, 54)
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("CHIME_TIE_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _interact() -> void:
	const KEY := "twin_lamp_well"
	await _arrive("lamp_well", 3884)
	var box: Chest = _map.active.marks[KEY]
	var before := GameManager.gold
	for dx in [91, -91, -91]:
		await _arrive("lamp_well", box.position.x + dx)
		_expect(InteractionFocus.focused == box and box.prompt_label.text == ("大钟" if dx < 0 else "小钟"),
				"the exact midpoint of the old blind strip belongs to the nearer bell")
		_press_interact()
		await _frames(6)
	var saved := SaveSystem.read_slot(SaveSystem.active_slot)
	_expect(box._unlatched() and not box._opened and saved.story_flags.get(KEY + "_tuned", false)
			and GameManager.gold == before, "a standing tune still leaves the coins inside")
	await _arrive("lamp_well", box.position.x)
	_press_interact()
	await _frames(8)
	_press_interact()
	await _frames(6)
	saved = SaveSystem.read_slot(SaveSystem.active_slot)
	_expect(box._opened and saved.story_flags.get(KEY, false) and GameManager.gold == before + box.data.gold,
			"one claim only")


func _reset() -> void:
	await _arrive("return_glow", 1925)
	var box: Chest = _map.active.marks.twin_return_glow
	var x: float = box.data.notes[0]
	var deck: PackedVector2Array
	for ledge in _room.decks:
		if ledge.surface[0].x < x and ledge.surface[-1].x > x:
			deck = ledge.surface
	await _on_snow(deck, x - 148)
	_rider.velocity.x = 475
	Input.action_press("move_right")
	Input.action_press("attack")
	await _frames(25)
	_expect(box._next == 0 and not box._calling, "no strike through a roof")
	await _arrive("return_glow", x - 284)
	await _coast(x - 118)
	Input.action_press("move_right")
	Input.action_press("attack")
	await _frames(11)
	_expect(box._next == 1, "first low hit")
	await _arrive("return_glow", _foot().x + 8)
	_expect(box._next == 0 and not box._calling, "no chain after resetting on the same snow")
	await _arrive("return_glow", x - 305)
	await _coast(box.data.notes[-1] + 560)
	_expect(box._next == 0 and not box._opened, "passing the cord is not a cut")


func _sweep(way: int, lead: int) -> void:
	var box: Chest = _map.active.marks["twin_" + _room.id]
	var targets: PackedFloat32Array = box.data.notes.duplicate()
	if way < 0:
		targets.reverse()
	var i := 0
	var gold := GameManager.gold
	Input.action_press("move_right" if way == 1 else "move_left")
	for tick in 970:
		await _frames(1)
		Input.action_release("attack")
		if i < targets.size() and (targets[i] - _foot().x) * way < lead:
			i += 1
			Input.action_press("attack")
		if box._opened:
			break
	_release()
	_expect(i == targets.size() and box._opened and GameManager.gold == gold + box.data.gold,
			_room.id + " short and long leads on a slope")
