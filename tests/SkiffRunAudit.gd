extends "res://tests/RidgeRide.gd"

const Race := preload("res://scripts/patrol/SkiffRun.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	var before := SaveSystem.capture_progress().duplicate(true)
	await _load_hill("MoonTraverse")
	await _arrive("wane_dock", 18600)
	_expect(not _map.active.has_node("SkiffRun"), "unassisted crossing before the harbour")
	await _leave_hill()
	await _load_hill("RimeWorks")
	# The ship is visible from the outbound trail, but the return rope
	# stays tied until the real buoy is put aboard, within this same room.
	var home := await _hook("skiff_hold", 1)
	_expect(not home._sailing, "no return run without the buoy")
	GameManager.set_story_flag("lost_buoy")
	await _swing(-1)
	_expect(home._sailing, "can board without changing rooms")
	Input.action_press("move_left")
	await _frames(17)
	_release()
	Input.action_press("move_right")
	await _frames(3)
	_expect(not home._sailing, "steer against the line to cast off")
	_release()
	await _frames(96)
	await _cross("skiff_hold", 0, "trim")
	await _cross("skiff_hold", 1, "miss")
	_expect(not GameManager.has_story_flag(Race.RESCUE), "an incomplete return stays replayable")
	SkillManager.unlock(SkillManager.Skill.PARALLEL_SKIING)
	await _cross("skiff_hold", 1, "trim")
	await _cross("boot_point", 0, "trim")
	await _cross("ice_pilot", 0, "trim")
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)
	_expect(GameManager.has_story_flag(Race.RESCUE), "a clean trip survives reloading")
	_expect(not GameManager.has_story_flag("blue_harbour"), "crossing the ice cannot sign the rescue ledger")
	await _load_hill("MoonTraverse")
	await _cross("wane_dock", 0, "trim")
	await _leave_hill()
	SaveSystem.apply_progress(before, true)
	GameManager.set_story_flag("blue_harbour")
	GameManager.set_story_flag(Gifts.FLOAT_RING.part)
	GameManager.set_story_flag(Gifts.FLOAT_RING.service)
	EquipmentManager.unequip(Gifts.FLOAT_RING.slot)
	await _load_hill("MoonTraverse")
	await _cross("wane_dock", 0, "bare")
	EquipmentManager.equip(Gifts.FLOAT_RING.slot)
	await _cross("wane_dock", 0, "float")
	await _leave_hill()
	for issue in failures:
		push_error(issue)
	if failures.is_empty():
		print("SKIFF_RUN_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _hook(key: String, index: int) -> Race:
	var route: Array = Race.COURSES[key][index]
	var way := signi(route[1] - route[0])
	await _arrive(key, route[0] - 39 * way)
	var ship: Race = _map.active.get_node_or_null("SkiffRun" if way > 0 else "SkiffHome")
	if ship:
		await _swing(way)
	return ship


func _cross(key: String, index: int, mode: String) -> void:
	var ship := await _hook(key, index)
	var label := key + " " + mode
	_expect(ship and ship._sailing, label + " catch the tow")
	if not ship or not ship._sailing:
		return
	var next := 0
	var held := 0
	var button := ""
	var health := GameManager.player_hp
	Input.action_press("move_right" if ship._way > 0 else "move_left")
	for frame in 1190:
		await get_tree().physics_frame
		if not ship._sailing:
			break
		if held > 0:
			held -= 1
			if held == 0:
				Input.action_release(button)
		if next >= ship._marks.size() or mode == "miss":
			continue
		var ahead := (ship._marks[next].x - _foot().x) * ship._way
		var low := ship._lamps[next]
		if ahead > (131 if low else 209):
			continue
		next += 1
		if low and mode != "trim":
			continue
		button = "brake" if low else "jump"
		held = 4 if low else 43
		Input.action_press(button)
	_release()
	_expect((_foot().x - ship._end) * ship._way >= 0 and not ship._sailing, label + " finish on the skis")
	_expect(GameManager.player_hp == health, label + " no fall or forced contact")
	for i in ship._marks.size():
		var caught := mode != "miss" and not (mode == "bare" and ship._lamps[i])
		_expect(ship._state[i] == (1 if caught else -1), label + " signal " + str(i))
