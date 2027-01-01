extends "res://tests/RidgeRide.gd"

# Save during the motion. A second drive is a return handle on the
# same machine, not a second socket or another copy of the relic.
const Book := preload("res://scripts/patrol/PassBook.gd")
const Pack := preload("res://scripts/systems/TrailPack.gd")
const Parts := Pack.Relics
const SOURCES := {"chime_tongue": "ladle_yard", "moon_vernier": "last_orbit"}


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	var clean := SaveSystem.capture_progress().duplicate(true)
	for id in SOURCES:
		SaveSystem.apply_progress(clean, true)
		await _test_tool(id, Parts.GAUGES[id])
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("CALIBRATION_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _approach(key: String, flag: String, side: int, focus := true):
	_room = _map.book.routes[key]
	var stop: Dictionary = _room.stops.filter(func(row): return row.flag == flag)[0]
	var at := Book.stop_seat(_room, stop).origin
	var path := Book.support(_room, stop.place)
	await _on_snow(path, at.x + side * 72)
	var start := _foot()
	await _frames(180)
	var mark = _map.active.marks[flag]
	_expect(_foot().distance_to(start) < 3 and mark.can_focus() == focus, key + " coast after braking")
	GameManager.chart_ground(_map.scene_file_path, key, _rider.global_position)
	_map.get_node("HUD/Minimap")._prints.encounter(_map, key)
	if focus:
		_expect(InteractionFocus.focused == mark, key + " right receiver")
	return mark


func _pin(id: String, key: String) -> bool:
	for site in _map.get_node("HUD/Minimap")._prints.known(key):
		if site.get("part", "") == id:
			return true
	return false


func _resume(area: String) -> void:
	var slot := SaveSystem.read_slot(SaveSystem.active_slot)
	await _leave_hill()
	SaveSystem.apply_progress(slot, true)
	await _load_hill(area)


func _test_tool(id: String, plan: Dictionary) -> void:
	var upper: String = plan.ends[0][0]
	var lower: String = plan.ends[1][0]
	var lab: String = plan.bench[0]
	GameManager.set_story_flag(Parts.SEALS[id][0])
	await _load_hill(plan.area)
	await _approach(lower, plan.drive, 1)
	_press_interact()
	await _frames(10)
	_expect(not GameManager.has_story_flag(plan.drive), id + " no premature fit")
	var find = await _approach(SOURCES[id], id, 1)
	_press_interact()
	await _frames(8)
	_expect(find.has_node("Cradle") and find.has_node("InHand") and id in Pack.contents(), id + " removed by hand")
	_expect(not _pin(id, lower), id + " not ready for the drive")
	await _approach(lab, plan.test, -1)
	_expect(_pin(id, lab), id + " calibration before assembly")
	_press_interact()
	await _frames(8)
	await _resume(plan.area)
	var tested = await _approach(lab, plan.test, 1, false)
	_expect(tested.taken and not tested.fitting.visible and id in Pack.contents(), id + " returned to the bag")
	_expect(not _pin(id, lab) and _pin(id, lower) and not _pin(id, upper), id + " one known drive")
	find = await _approach(SOURCES[id], id, -1, false)
	_expect(find.has_node("Cradle") and not find.visual_root.visible, id + " empty cradle")
	await _approach(upper, plan.drive, 1)
	_expect(_pin(id, lower) and _pin(id, upper), id + " both visits")
	_press_interact()
	await _frames(8)
	await _resume(plan.area)
	_expect(not _pin(id, lower) and not _pin(id, upper) and id not in Pack.contents(), id + " single assembly")
	for end in plan.ends:
		var drive = await _approach(end[0], plan.drive, -1, false)
		_expect(drive.main.running and drive.main.socket.is_visible_in_tree(), end[0] + " seated after reload")
	await _leave_hill()
