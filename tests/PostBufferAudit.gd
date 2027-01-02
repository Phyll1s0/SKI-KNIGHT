extends "res://tests/RidgeRide.gd"

const MOUTHS := {
	"ForestPost": [
		["fir_line", "post_yard"], ["fir_line", "west"], ["post_yard", "timber_cut"],
		["sled_shop", "post_yard"], ["white_mail", "east"],
		["frost_hand", "reed_house"], ["frost_hand", "bell_cap"],
	],
	"RimeWorks": [["rime_tail", "west"], ["silt_mouth", "east"]],
	"WindAbbey": [["nunatak", "west"], ["wake_arch", "east"]],
}


func _ready() -> void:
	_start(_run)


func _run() -> void:
	TrailOptions.values.titles = false
	for zone in MOUTHS:
		await _load_hill(zone)
		for pair in MOUTHS[zone]:
			var room: Dictionary = _map.book.routes[pair[0]]
			var mouths: Array = room.ports.filter(func(p): return p.target == pair[1] and not p.has("lamp"))
			_expect(mouths.size() == 1, "one end stop at " + str(pair))
			if mouths.size() == 1:
				await _hold_direction(room, mouths[0])
		await _leave_hill()
	for message in failures: print("POST_BUFFER_FAIL ", message)
	if failures.is_empty(): print("POST_BUFFER_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _hold_direction(room: Dictionary, gate: Dictionary) -> void:
	var here: Vector2 = gate.place
	var side := 1.0 if here.x > 1100 else -1.0
	var toward := "move_right" if side > 0 else "move_left"
	var away := "move_left" if side > 0 else "move_right"
	var label: String = room.id + " / " + gate.target
	await _arrive(room.id, here.x - side * 398)
	_rider.velocity.x = side * 655
	Input.action_press(toward)
	await _frames(110)
	var first := _foot()
	var still := true
	for n in 68:
		await get_tree().physics_frame
		if not _rider.is_on_floor() or absf(_rider.velocity.x) > 0.1 or _foot().distance_to(first) > 0.1 \
				or _rider._current_anim_name != "idle":
			still = false
	_expect(still, label + " no repeated push against the same buffer")
	var near := (first.x - here.x) * side
	_expect(near > 0 and near < 235, label + " stop on the intended side")
	if room.id != "frost_hand":
		_expect(InteractionFocus.focused != null, label + " door stays in reach at the stop")
	Input.action_release(toward)
	Input.action_press(away)
	await _frames(9)
	_expect((_foot().x - first.x) * side < -2, label + " retreat on the next input")
	Input.action_press("jump")
	await _frames(11)
	_expect(not _rider.is_on_floor() and _foot().y < first.y - 31, label + " a wall cannot pin a jump")
	_release()
