extends "res://tests/FirstAscentAudit.gd"

const Wind := preload("res://scripts/patrol/WindWall.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
var peak: Node


func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-") or GameManager.developer_mode_enabled:
		get_tree().quit(2)
		return
	peak = load("res://scenes/maps/MoonTraverse.tscn").instantiate()
	peak.area_title = ""
	get_tree().root.add_child(peak)
	get_tree().current_scene = peak
	rider = peak.get_node("Player")
	await _place("blue_rise", 1270, 0)
	_expect(not peak.active.gates.red_angle.can_focus(), "unvisited pass opened from the wrong bank")
	await _place("red_angle", 4830, -2)
	_expect(not _wind()._steady, "summit initially alternating")
	await _place("red_angle", 4654, -2)
	_hold([KEY_A])
	await _frames(4)
	await _hop(KEY_A, 84)
	_hold([KEY_S])
	await _frames(22)
	_expect(rider.is_on_floor() and _at().x < 4000 and _at().y < 550,
			"slow start from the arch shoulder: " + str(_at()))
	await _place("red_angle", 5131, -2)
	await _slack()
	var hp: int = rider.hp
	_hold([KEY_A])
	await _until(4925, -1)
	await _hop(KEY_A, 63)
	_hold([KEY_S])
	await _frames(41)
	_expect(rider.hp == hp and rider.is_on_floor() and _at().y > 600, "missed gust must land on the arch")
	await _place("flag_base", 5415)
	await _hop(KEY_D, 42)
	_expect(not _wind()._crossed, "jump under the mast")
	await _place("flag_base", 5360, 0)
	await _slack()
	_hold([KEY_D])
	await _frames(12)
	await _hop(KEY_D, 51)
	_hold([KEY_S])
	await _frames(59)
	_expect(not GameManager.has_story_flag(Wind.FIRST) and rider.is_on_floor(), "recover from a missed gust")
	await _place("flag_base", 3735)
	_hold([KEY_D])
	await _until(3960, 1)
	await _hop(KEY_D, 27)
	_hold([KEY_D])
	await _until(5270, 1)
	await _stop_at(peak.active.route.origin.x + 5330)
	_expect(_at().y < 715, "missed the first roof " + str(_at()))
	await _slack()
	_hold([KEY_D, KEY_J])
	await _frames(9)
	_expect(_wind()._loose > 0, "a blade stroke can fill the flag")
	await _sail(KEY_D, 6595)
	_expect(GameManager.has_story_flag(Wind.FIRST), "low flag did not catch")
	await _place("flag_base", 10545)
	var race := preload("res://tests/PatrolRider.gd").new()
	race.attach(self, false)
	await race.vault("rise_one")
	_expect(not race.failed and GameManager.has_story_flag("rise_one"), "normal first vault")
	await _place("red_angle", 4940, -2)
	_expect(_wind()._steady and not peak.active.gates.blue_rise.can_focus(), "return flag must fill before passage")
	_hold([KEY_A])
	await _until(4670, -1)
	await _sail(KEY_A, 3300)
	_expect(GameManager.has_story_flag(Wind.RIDGE), "westward crossing")
	for dest in ["blue_rise", "red_angle"]:
		if not peak.active.gates.has(dest):
			failures.append("lost the return path to " + dest)
			break
		var gate = peak.active.gates[dest]
		_expect(gate.can_focus() and InteractionFocus.focused == gate, "unavailable " + dest)
		await _tap(KEY_F)
		_hold([KEY_S])
		await _frames(110)
		_expect(peak.active.route.id == dest and rider.is_on_floor(), "missed " + dest)
	_expect(not GameManager.has_story_flag("rise_two") and not GameManager.has_story_flag("old_summit"), "skip")
	_hold([])
	for problem in failures:
		push_error(problem)
	if failures.is_empty():
		print("WIND_WALL_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _place(id: String, x: int, line := -1) -> void:
	var room: Dictionary = peak.book.routes[id]
	var bed: PackedVector2Array = room.ground
	if line == -2:
		bed = room.sections[1].bridge
	elif line >= 0:
		bed = room.flag_banks[line]
	_hold([KEY_S])
	rider.travel_rescue_passage(room.origin + Land.foot(bed, x) + Vector2.UP * 26)
	peak._refresh_room_membership()
	await _frames(14)
	_expect(rider.is_on_floor(), id + " missing support")


func _wind() -> Wind:
	return peak.active.get_node("WindWall")


func _at() -> Vector2:
	return peak.active.to_local(rider.global_position)


func _slack() -> void:
	for i in 275:
		if _wind()._strength < 0.01 and _wind()._phase < 2.1:
			return
		await _frames(1)
	failures.append("no lull")


func _until(x: int, side: int) -> void:
	for i in 470:
		if (_at().x - x) * side >= 0:
			return
		await _frames(1)
	failures.append("could not reach %d from %s" % [x, _at()])


func _sail(dir: Key, x: int) -> void:
	print("WIND ", _at(), " ", rider.velocity)
	await _hop(dir, 68)
	print("AIR ", _at(), " ", rider.velocity, " ", _wind()._crossed)
	await _stop_at(peak.active.route.origin.x + x)
	print("LANDED ", _at(), " ", rider.velocity)
	_expect(_at().y < 566, "lost the lee bank " + str(_at()))
