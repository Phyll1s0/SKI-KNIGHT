extends "res://tests/MedicineTowAudit.gd"

const Race := preload("res://scripts/patrol/SkiffRun.gd")
const Sail := preload("res://scripts/patrol/ParcelGifts.gd")

func _run() -> void:
	TrailOptions.values.input_hints = true
	TrailOptions.values.titles = false
	await _open()
	await _on_snow(_hall.ground, 1654)
	_expect(_tow._offer == Tow.FREE, "a short line does not reach the outer bank")
	await _leave_hill()
	_hall = null
	for key in ["rime_gauge", "rime_inlet", "rime_raised", "rime_balanced"]:
		GameManager.set_story_flag(key)
	var start := SaveSystem.capture_progress().duplicate(true)
	for mode in ["ordinary", "miss", "back", "stop", "leave", "float", "timed", "swing"]:
		SaveSystem.apply_progress(start.duplicate(true), true)
		if mode == "float":
			GameManager.set_story_flag(Sail.FLOAT_RING.part)
			GameManager.set_story_flag(Sail.FLOAT_RING.service)
			EquipmentManager.equip(Sail.FLOAT_RING.slot)
		await _load_hill("RimeWorks")
		await _arrive("silt_mouth", 22120)
		_map.make_camp(_rider.global_position)
		SaveSystem.save()
		await _run_heat(mode)
		await _leave_hill()
		var win: bool = mode in ["timed", "swing", "float"]
		var save := SaveSystem.read_slot(SaveSystem.active_slot)
		_expect(save.story_flags.get(Race.TOW, false) == win, "earned rope only " + mode)
		_expect(not save.story_flags.get(Race.RESCUE, false), "not a rescue " + mode)
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _open()
	await _on_snow(_hall.ground, 1654)
	_expect(_tow._offer == Tow.TRESTLE, "saved long line")
	await _jump_for(1, _tow._right[Tow.TRESTLE])
	_expect(not GameManager.has_story_flag(Hall.RELEASE) and not _tow._grips[Tow.SLED].visible, "still need the pin")
	await _leave_hill()
	for issue in failures: print("SKIFF_TOW_FAIL ", issue)
	if failures.is_empty(): print("SKIFF_TOW_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _foot() -> Vector2:
	if is_instance_valid(_hall):
		return super._foot()
	return _map.active.to_local(_rider.global_position + BOOTS)


func _run_heat(mode: String) -> void:
	var race: Race = _map.active.get_node("SkiffRun")
	var gate = _map.active.gates.east
	var swung := false
	var tied := false
	var caught := false
	var trimmed := false
	var jumped := false
	var n := 0
	var command := ""
	var hp := GameManager.player_hp
	Input.action_press("move_right")
	for tick in 620:
		await get_tree().physics_frame
		var x := _foot().x
		if n > 0:
			n -= 1
			if n == 0: Input.action_release(command)
		if mode == "swing" and x > race._knot.x - 133 and not swung:
			swung = true
			command = "attack"
			n = 5
			Input.action_press(command)
		if mode not in ["swing", "ordinary"] and x > race._knot.x - 55 and not tied:
			tied = true
			Input.action_release("move_right")
			var at := _foot()
			_expect(InteractionFocus.focused == race.get_node("TowRing"), mode + " find ring at speed")
			_press_interact()
			await _frames(99)
			_expect(race._tied and absf(_foot().x - at.x) < 23, mode + " can read at rest " + str(_foot() - at))
			if mode == "leave":
				_rider.travel_rescue_passage(_rider.global_position + Vector2.RIGHT * 4)
				await _frames(5)
				_expect(not race._tied and not race._sailing, "a reset releases the mooring")
				break
			Input.action_press("move_right")
		if race._sailing and not caught:
			caught = true
			if mode in ["back", "stop"]:
				Input.action_release("move_right")
				Input.action_press("move_left" if mode == "back" else "brake")
				await _frames(82)
				_expect(not race._sailing, mode + " drop the tow")
				break
		if x > race._marks[0].x - 175 and not trimmed and mode in ["timed", "swing"]:
			trimmed = true
			command = "brake"
			n = 5
			Input.action_press(command)
		if x > race._marks[1].x - 209 and not jumped and mode in ["timed", "swing", "float"]:
			jumped = true
			command = "jump"
			n = 43
			Input.action_press(command)
		if x > race._end + 12:
			break
	_release()
	print("SKIFF_HEAT ", mode, " ", _foot(), " ", race._state, " ", caught)
	_expect(hp == GameManager.player_hp and not gate.locked(), mode + " eastern gate remains safe")
	_expect(caught == (mode not in ["ordinary", "leave"]), mode + " controlled departure")
	_expect(not race._sailing, mode + " released at the landing")
