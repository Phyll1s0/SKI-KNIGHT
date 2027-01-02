extends "res://tests/RidgeRide.gd"

const Part := preload("res://scripts/systems/TrailRelics.gd")
const SAMPLE := [
	["ForestPost", "lantern_crane", "purse_lantern_crane"],
	["ForestPost", "sled_shop", "post_sled_runner"],
	["RimeWorks", "standpipe", "rime_gauge"],
	["WindAbbey", "wind_vane_room", "abbey_vane"],
	["ChimeFault", "ladle_yard", "chime_tongue"],
	["MoonTraverse", "last_orbit", "moon_vernier"],
]


func _ready() -> void:
	_start(_run)


func _run() -> void:
	for entry in SAMPLE:
		await _load_hill(entry[0])
		await _try_seal(entry[1], entry[2])
		await _leave_hill()
	await _interruptions()
	for issue in failures:
		push_error(issue)
	if failures.is_empty():
		print("WORKING_CLASP_AUDIT_OK")
	get_tree().quit(int(not failures.is_empty()))


func _try_seal(room: String, key: String) -> void:
	var task: Dictionary = _map.book.routes[room].stops.filter(func(t): return t.flag == key)[0]
	var seat: Vector2 = _map.book.stop_seat(_map.book.routes[room], task).origin
	await _arrive(room, 1200)
	await _on_snow(_map.book.support(_room, task.place), seat.x)
	var box = _map.active.marks[key]
	var guard: String = task.sentry if task.has("sentry") else Part.SEALS[key][0]
	var money := GameManager.gold
	_expect(InteractionFocus.focused == box and "按住" in box.prompt_label.text, key + " offers a hold")
	var pad := room in ["standpipe", "ladle_yard"]
	_hold(true, pad)
	await _frames(40)
	_expect(box.has_node("WorkingClasp") and not box._opened, key + " shows progress")
	await _frames(19)
	_hold(false, pad)
	await _frames(4)
	_expect(box._opened and not box.has_node("WorkingClasp"), key + " opens by hand")
	_expect(not GameManager.has_story_flag(guard) and is_instance_valid(_map.active.actors[guard]),
			key + " no phantom victory")
	var paid: int = money + task.get("gold", 0)
	_expect(GameManager.gold == paid, key + " one reward")
	var slot := SaveSystem.read_slot(SaveSystem.active_slot)
	_expect(slot.story_flags.get(key, false) and not slot.story_flags.get(guard, false)
			and slot.gold == paid, key + " persists only the opening")
	box.use_focused()
	_expect(GameManager.gold == paid, key + " claiming twice is harmless")


func _interruptions() -> void:
	await _load_hill("ForestPost")
	var key := "purse_saw_bridge"
	await _arrive("saw_bridge", 1000)
	var box = _map.active.marks[key]
	var guard = _map.active.actors[box.data.sentry]
	guard.process_mode = PROCESS_MODE_DISABLED
	for kind in ["release", "reset", "pause", "jump", "hurt"]:
		await _on_snow(_room.ground, box.position.x)
		_hold(true)
		await _frames(15)
		_expect(box.has_node("WorkingClasp"), kind + " starts a real hold")
		match kind:
			"release": _hold(false)
			"reset": _rider.travel_rescue_passage(_rider.global_position)
			"pause":
				get_tree().paused = true
				await _frames(3)
				get_tree().paused = false
			"jump": Input.action_press("jump")
			"hurt": _rider.take_damage(3, _rider.global_position + Vector2.LEFT * 60)
		await _frames(49)
		_hold(false)
		_release()
		_expect(not box._opened and not box.has_node("WorkingClasp") and not GameManager.has_story_flag(key),
				kind + " discards progress")
	await _frames(75)
	for pad in [true, false]:
		await _on_snow(_room.ground, box.position.x - 48)
		Input.action_press("move_right")
		_rider.velocity.x = 540
		var start := _foot().x
		_hold(true, pad)
		await _frames(38 if pad else 58)
		_hold(false, pad)
		_expect(absf(_foot().x - start) < 30 and box._opened != pad, "catch the clasp while steering")
		await _frames(69)
		_expect(_foot().x - start > 133, "steer again after letting go or finishing")
		_release()
	await _leave_hill()


func _hold(down: bool, pad := false) -> void:
	if pad:
		var button := InputEventJoypadButton.new()
		button.device = 0
		button.button_index = JOY_BUTTON_B
		button.pressed = down
		Input.parse_input_event(button)
	else:
		var key := InputEventKey.new()
		key.keycode = KEY_F
		key.physical_keycode = KEY_F
		key.pressed = down
		Input.parse_input_event(key)
