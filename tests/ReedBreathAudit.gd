extends "res://tests/FirstAscentAudit.gd"

const Reed := preload("res://scripts/patrol/ReedBreath.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
var cave: Node


func _run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-") or GameManager.developer_mode_enabled:
		get_tree().quit(2)
		return
	cave = load("res://scenes/maps/ChimeFault.tscn").instantiate()
	cave.area_title = ""
	get_tree().root.add_child(cave)
	get_tree().current_scene = cave
	rider = cave.get_node("Player")
	await _place("diapason")
	_expect(not _chest()._pressure, "silent pipes before the two voices")
	await _place("prayer_reed", false)
	_expect(_wind() < 0, "cold air initially blows west")
	await _hop(KEY_A, 45)
	_expect(not _chest()._spent and not GameManager.has_story_flag(Reed.HIGH), "jump below the arch")
	await _place("bass_court")
	_hold([KEY_D])
	await _frames(22)
	_expect(not _chest()._spent and rider.is_on_floor(), "cross the bellows without jumping")
	await _place("bass_court")
	await _hop(KEY_D, 2)
	_hold([KEY_D])
	await _frames(48)
	_expect(not GameManager.has_story_flag(Reed.LOW) and rider.velocity.y >= 0, "tap releases the air early")
	await _place("bass_court")
	await _ride(KEY_D, 7350, 75)
	_expect(GameManager.has_story_flag(Reed.LOW) and cave.heat > 0, "missing low stop")
	await _place("prayer_reed")
	_expect(_wind() > 0, "opposite wind in the organ gallery")
	await _ride(KEY_A, 9560, 58)
	_expect(_chest()._heard == 1 and not GameManager.has_story_flag(Reed.HIGH), "half of the answer")
	await _cross(9780, 10840)
	_expect(GameManager.has_story_flag(Reed.HIGH), "missing high stop")
	await _place("diapason")
	_expect(_chest()._pressure, "the two stops should supply the last bellows")
	await _ride(KEY_D, 11820, 76)
	await _cross(12274, 12950)
	_expect(GameManager.has_story_flag(Reed.CHOIR), "missing echo at the final lip")
	await _cross(13315, 13975)
	_expect(cave.active.to_local(rider.global_position).y < 700, "the last lip reaches the lift")
	await _place("bass_court")
	_expect(_chest()._lit, "a return visit keeps the stop open")
	_hold([])
	for problem in failures:
		push_error(problem)
	if failures.is_empty():
		print("REED_BREATH_AUDIT_OK")
	get_tree().quit(0 if failures.is_empty() else 1)


func _chest() -> Reed:
	return cave.active.get_node("ReedBreath")


func _wind() -> float:
	for activity in cave.active.activities:
		if activity.kind == "gust":
			return activity.heading
	return 0.0


func _place(id: String, upper := true) -> void:
	var room: Dictionary = cave.book.routes[id]
	var bed: PackedVector2Array = room.sections[3].bridge if id == "prayer_reed" and upper else room.ground
	var spot := Land.foot(bed, Reed.START[id])
	rider.travel_rescue_passage(room.origin + spot + Vector2.UP * 26)
	cave._refresh_room_membership()
	_hold([KEY_S])
	await _frames(12)
	_expect(rider.is_on_floor(), id + " missing support")


func _ride(direction: Key, x: int, held: int) -> void:
	_hold([direction])
	await _frames(6)
	await _hop(direction, held)
	await _stop_at(cave.active.route.origin.x + x)
	var pos: Vector2 = cave.active.to_local(rider.global_position)
	_expect(pos.y < 625, "undershot upper pipe: " + str(pos))


func _cross(lip: int, end: int) -> void:
	_hold([KEY_D])
	for i in 160:
		if cave.active.to_local(rider.global_position).x >= lip:
			break
		await _frames(1)
	await _hop(KEY_D, 36)
	await _stop_at(cave.active.route.origin.x + end)
