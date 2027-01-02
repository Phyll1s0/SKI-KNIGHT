extends "res://tests/RidgeRide.gd"

const Wave := preload("res://scripts/patrol/WhaleWake.gd")
const Ring := Wave.Gifts.FLOAT_RING
var _wake: Wave
var _way := 1


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	TrailOptions.values.input_hints = true
	EquipmentManager.ensure_departure_goggles()
	var fresh := SaveSystem.capture_progress().duplicate(true)
	await _load_hill("MoonTraverse")
	for key in Wave.HEIGHTS:
		await _plain(key)
		await _break_off(key, true)
		await _break_off(key, false)
		GameManager.set_story_flag(Wave.Lake._reply(Wave.HEIGHTS[key][4], 0))
		await _sail(key, false, true)
	GameManager.set_story_flag(Wave.Lake._reply("colour_pass", 1))
	await _sail("mercury_bowl", false, false)
	await _sail("lens_cell", true, true)
	await _sail("lens_cell", false, false, true)
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	await _load_hill("MoonTraverse")
	for key in Wave.HEIGHTS:
		await _setup(key)
		_expect(_wake._seen and _wake._age < 0, key + " restore the star but no ribbon")
		_survey(false)
	GameManager.set_story_flag(Wave.Lake._reply("undertone", 0))
	GameManager.set_story_flag(Wave.Lake._reply("undertone", 1))
	await _sail("mercury_bowl", true, true)
	await _leave_hill()
	SaveSystem.apply_progress(fresh, true)
	EquipmentManager.unequip(Ring.slot)
	GameManager.set_story_flag(Ring.part)
	GameManager.set_story_flag(Ring.service)
	await _load_hill("MoonTraverse")
	await _sail("mercury_bowl", false, false)
	EquipmentManager.equip(Ring.slot)
	await _sail("mercury_bowl", true, false)
	await _sail("lens_cell", true, false)
	_press_interact()
	await _frames(4)
	_expect(GameManager.has_story_flag("polar_film"), "press to take the lens")
	_expect(not GameManager.has_story_flag("old_summit"), "no summit from reaching the shelf")
	await _leave_hill()
	SaveSystem.apply_progress(fresh, true)
	GameManager.set_story_flag(Wave.Needle.EYE)
	await _load_hill("MoonTraverse")
	await _sail("lens_cell", true, false)
	await _sail("mercury_bowl", true, true)
	await _sail("mercury_bowl", false, false, true)
	await _leave_hill()
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("WHALE_WAKE_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _setup(key: String, offset := -535) -> void:
	var plan: Array = Wave.HEIGHTS[key]
	_way = plan[1]
	await _arrive(key, plan[0] + offset * _way)
	_wake = _map.active.get_node("WhaleWake")
	_survey(false)


func _survey(solid: bool) -> void:
	var runs: Array = _map.get_node("HUD/Minimap")._survey.floor_runs(_room.id)
	var open := 0
	for i in _wake._faces.size():
		var a := _wake.to_global(_wake._rail[i])
		var b := _wake.to_global(_wake._rail[i+1])
		var present := not _wake._faces[i].disabled
		open += int(present)
		_expect(runs.has([a, b, false]) == present, _room.id + " ink follows the wave")
	_expect((open > 0) == solid, _room.id + " solid panels " + str(open))


func _plain(key: String) -> void:
	await _setup(key)
	var start := _wake.position.x
	await _coast(start + _way * 990)
	_expect(_wake._age < 0 and not _wake._seen, key + " no forced launch")
	await _coast(start + _way * 64)
	Input.action_press("move_left" if _way > 0 else "move_right")
	Input.action_press("jump")
	await _frames(7)
	_release()
	_expect(_wake._age < 0 and not _rider.is_on_floor(), key + " ordinary reverse jump")


func _break_off(key: String, hurt: bool) -> void:
	await _setup(key, -67)
	Input.action_press("jump")
	await _frames(7)
	_release()
	await _frames(23)
	_survey(true)
	if hurt:
		_rider.take_damage(1)
	else:
		_rider.travel_rescue_passage(_rider.global_position)
	await _frames(3)
	_survey(false)
	_expect(not _wake._seen and _wake._age < 0, key + " abandon mid-flight")


func _sail(key: String, high: bool, early: bool, brake := false) -> void:
	await _setup(key)
	var label := "%s high %s early %s brake %s" % [key, high, early, brake]
	var first := -1
	var second := -1
	var goal := _wake.position + _wake._banks[int(high)]
	var item: Node2D = _map.active.marks.polar_film if key == "lens_cell" else _map.active.gates.pale_scale
	var hp := GameManager.player_hp
	_rider.velocity.x = (193 if early else 583) * _way
	Input.action_press("move_right" if _way > 0 else "move_left")
	for tick in 450:
		await get_tree().physics_frame
		var x := (_foot().x - _wake.position.x) * _way
		if first < 0 and x >= (-385 if early else 49):
			first = tick
			Input.action_press("jump")
		elif first >= 0 and tick == first + 4:
			Input.action_release("jump")
		if _wake._aboard and x >= (417 if early else 772) and second < 0:
			second = tick
			_survey(true)
			if brake:
				Input.action_press("brake")
			Input.action_press("jump")
		if second < 0:
			continue
		if tick == second + 4:
			Input.action_release("jump")
			Input.action_release("brake")
			_expect(_wake._aim == int(high), label + " target")
		if tick == second + 13 and early:
			_release()
		if tick > second + 16 and _rider.is_on_floor():
			break
	_release()
	_expect(first >= 0 and second > first, label + " both jumps")
	_expect(_rider.is_on_floor() and _foot().distance_to(goal) < 119, label + " land " + str(_foot()))
	_expect(_wake._seen and GameManager.player_hp == hp, label + " dry landing")
	await _frames(32)
	_survey(false)
	_expect(item.can_focus() == high, label + " intentional stop at shelf")
	_expect(not GameManager.has_story_flag("polar_film"), label + " pickup requires input")
