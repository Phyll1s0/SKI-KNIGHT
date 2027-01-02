extends "res://tests/RidgeRide.gd"

# The mirror only repeats a completed stroke. If a pass or a high
# jump takes the target off that bank, the rider below is already clear.
const Guard := preload("res://scripts/enemies/MirrorSkater.gd")


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	EquipmentManager.ensure_departure_goggles()
	await _load_hill("MoonTraverse")
	for room in ["moon_eye", "meridian"]:
		for way in [1, -1]:
			await _stroke(room, way, true)
			await _stroke(room, way, false)
	await _leave_hill()
	for problem in failures:
		push_error(problem)
	if failures.is_empty():
		print("MIRROR_STROKE_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _stroke(room: String, way: int, leave: bool) -> void:
	var side: Dictionary = _map.book.routes[room]
	var post: Dictionary = side.stops.filter(func(t): return t.get("actor") == "MirrorSkater")[0]
	var center: float = post.place.x
	await _arrive(room, center + 555 * way)
	var guard: Guard = _map.active.actors[post.flag]
	guard.global_position = guard.get_meta("combat_spawn_position")
	guard.velocity = Vector2.ZERO
	guard.face = -way
	guard._enter(Guard.Beat.GLIDE)
	await _arrive(room, center + 198 * way)
	Input.action_press("brake")
	_rider._invincible_timer = 5.0
	for i in 149:
		await _frames(1)
		if guard.state == Guard.Beat.CROSS:
			break
	await _frames(12)
	var nameplate := room + " " + str(way)
	_expect(guard.state == Guard.Beat.CROSS and guard.velocity.x * way > 600,
			nameplate + " provoke a real charge before testing the stop")
	var here := guard.position.x
	var tip := guard.start.x + guard.face * guard.distance
	if leave:
		var afar := Land.foot(_room.ground, center - 854 * way)
		_rider.travel_rescue_passage(_room.origin + afar + Vector2.UP * 28)
	var echo := false
	var farthest := here
	for i in 66:
		await _frames(1)
		if (guard.position.x - farthest) * way > 0:
			farthest = guard.position.x
		if guard.state == Guard.Beat.ECHO:
			echo = true
	_expect((farthest + _room.origin.x - tip) * way < 2, nameplate + " never skate beyond the warning")
	if leave:
		_expect(not echo and absf(farthest - here) < 2, nameplate + " no slide or echo after the lane breaks")
	else:
		_expect(guard.struck and echo and absf(guard.ghost.x - tip) < 9, nameplate + " complete the original sweep")
	_release()
