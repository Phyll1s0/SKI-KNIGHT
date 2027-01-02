extends "res://tests/RidgeRide.gd"

const Canal := preload("res://scripts/systems/CastingCanal.gd")
const Rig := preload("res://scripts/systems/BridgeBelay.gd")
const Car := preload("res://scripts/systems/CableCar.gd")
var _hall: Canal
var _line: Rig


func _ready() -> void:
	_start(_journey)


func _journey() -> void:
	TrailOptions.values.titles = false
	TrailOptions.values.input_hints = true
	EquipmentManager.ensure_departure_goggles()
	GameManager.set_story_flag(Canal.NOTE)
	await _load_hill("IceCave")
	_hall = _map.get_node("CastingCanal")
	_line = _hall.get_node("FurnaceBelay")
	_room = {"origin":_hall.global_position, "id":"foundry"}
	var sand: Car = _hall.get_node("SandSling")
	await _on_snow(_hall.ground, 7140)
	await _frames(65)
	_expect(not sand.is_active() and _line._launch == Rig.FREE, "the idle bucket gives no shortcut")
	GameManager.set_story_flag(Canal.CLAPPER)
	GameManager.set_story_flag(Canal.TONGUE)
	_hall._refresh_bells()
	for skill in SkillManager.KEEPER_TURNS:
		SkillManager.unlock(skill)
	await _loft()
	await _runoff()
	await _rescue()
	await _abandon()
	await _door()
	await _leave_hill()
	for note in failures:
		push_error(note)
	if failures.is_empty():
		print("FURNACE_BELAY_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _foot() -> Vector2:
	return _hall.to_local(_rider.global_position + BOOTS)


func _loft() -> void:
	var loft: Car = _hall.get_node("CrownSling")
	await _on_snow(_hall._lift_steam._drum, 875)
	Input.action_press("brake")
	await _frames(292)
	_expect(loft._arrived and loft._on_deck(_rider) and absf(_foot().y - 444) < 4,
			"the upper basket waits at the end of the roof")
	_expect(InteractionFocus.idle_caption == Car.BACK, "show the return once the lift has stopped")
	_release()
	await _frames(6)
	Input.action_press("brake")
	await _frames(295)
	_expect(loft._on_deck(_rider) and _on(_hall._lift_steam._drum) and _line._lesson.knows(Car.BACK),
			"a ski overlapping the stone lip still rides the basket down")
	_expect(absf(_foot().x - loft.position.x) < 74, "both skis are clear of the upper shelf")
	_release()
	await _frames(5)
	Input.action_press("brake")
	await _frames(88)
	_expect(_foot().y > 520 and _foot().y < 980, "leave the ascending basket halfway")
	_release()
	Input.action_press("move_left")
	await _frames(41)
	_release()
	await _wait_for_line()
	await _frames(190)
	_expect(_rider.is_on_floor() and _rider.hp == GameManager.player_max_hp,
			"pay out from the moving cabin to land safely in the kiln")


func _wait_for_line() -> void:
	for t in 144:
		await get_tree().physics_frame
		if _line._pin.is_finite():
			return
	_expect(false, "the line engaged over the gap")


func _runoff() -> void:
	await _on_snow(_hall._lift_steam._east, 6400)
	Input.action_press("move_left")
	await _wait_for_line()
	await _frames(24)
	_expect(absf(_foot().x - 5325) < 86, "enter the side chimney on the way down")
	_release()
	Input.action_press("brake")
	await _frames(5)
	_expect(_line._pull, "a fresh brake takes up the slack")
	_release()
	await _land()
	_expect(_on(_hall._lift_steam._east) and _line._lesson.knows(Rig.CUE),
			"the draft cannot cut a return short")


func _rescue() -> void:
	var edge := _hall._lift_steam._east
	# Recall the sling and cross its entire plank at speed.
	await _on_snow(edge, 7012)
	await _frames(174)
	await _on_snow(edge, 6660)
	Input.action_press("move_right")
	await _wait_for_line()
	_expect(_line._pin.x > 6940 and _foot().x > 7280, "tie to the right lip of the curved span")
	_release()
	Input.action_press("brake")
	await _frames(5)
	_release()
	await _land()
	_expect(_on(edge) and _rider.hp == GameManager.player_max_hp, "regain the same span")


func _abandon() -> void:
	await _on_snow(_hall._lift_steam._drum, 946)
	Input.action_press("move_left")
	await _wait_for_line()
	_release()
	_rider.travel_rescue_passage(_rider.global_position + Vector2.RIGHT)
	Input.action_press("brake")
	await _frames(4)
	_expect(not _line._pin.is_finite() and not _line._pull and _rider.velocity.y >= 0,
			"a short passage also detaches the cable")
	_release()


func _door() -> void:
	var pour := Rig.Banks.Snow.rail_edge(_hall.get_node("Pour"))
	var door := _hall.get_node("Ingot")
	await _on_snow(pour, 6360)
	Input.action_press("move_right")
	await _frames(157)
	_release()
	_expect(_on(pour) and InteractionFocus.focused == door, "the buffer stops within reach of the door")
	_press_interact()
	await _frames(55)
	_expect(InteractionFocus.focused == door.other and GameManager.current_room_id == "rescue_cast_pit",
			"enter the pit from the buffer")
	_press_interact()
	await _frames(55)
	_expect(_on(pour) and InteractionFocus.focused == door, "the return puts the boots on the roof")
	await _on_snow(pour, 7260)
	await _coast(7040)
	_expect(door.can_focus(), "a skier behind the timber can still slide back")
