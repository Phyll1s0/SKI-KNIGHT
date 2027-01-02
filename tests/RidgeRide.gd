extends "res://tests/SkiTraversalAudit.gd"

const Land := preload("res://scripts/patrol/Relief.gd")
const BOOTS := Vector2.DOWN * 24
const TRAIL_KEYS := {
	KEY_A: JOY_BUTTON_DPAD_LEFT, KEY_D: JOY_BUTTON_DPAD_RIGHT, KEY_SPACE: JOY_BUTTON_A,
	KEY_J: JOY_BUTTON_X, KEY_F: JOY_BUTTON_B
}
var _map: Node2D
var _rider: CharacterBody2D
var _room: Dictionary


func _start(ride: Callable) -> void:
	if DisplayServer.get_name() != "headless" or SaveSystem.has_save() or GameManager.developer_mode_enabled \
			or not OS.get_user_data_dir().get_file().begins_with("Skiknight-Campaign-QA-"):
		get_tree().quit(2)
		return
	process_mode = PROCESS_MODE_ALWAYS
	ride.call_deferred()


func _load_hill(zone: String) -> void:
	_map = load("res://scenes/maps/" + zone + ".tscn").instantiate()
	_map.area_title = ""
	get_tree().root.add_child(_map)
	get_tree().current_scene = _map
	await _frames(8)
	_rider = _map.get_node("Player")


func _leave_hill() -> void:
	_release()
	get_tree().current_scene = self
	_map.free()
	await _frames(5)


func _release() -> void:
	for action in ["brake", "move_left", "move_right", "jump", "attack"]:
		if Input.is_action_pressed(action):
			Input.action_release(action)


func _ski_input(code: Key, down: bool, pad: bool) -> void:
	if pad:
		var button := InputEventJoypadButton.new()
		button.device = 0
		button.button_index = TRAIL_KEYS[code]
		button.pressed = down
		Input.parse_input_event(button)
	else:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
	Input.flush_buffered_events()


func _arrive(key: String, x: float) -> void:
	_release()
	GameManager.heal(999)
	_room = _map.book.routes[key]
	Input.action_press("brake")
	_rider.travel_rescue_passage(_room.origin + Land.foot(_room.ground, x) + Vector2.UP * 28)
	await _frames(12)
	Input.action_release("brake")
	_expect(_rider.is_on_floor() and _map.active.route.id == key, key + " enter on snow")


# Collect the actual two props. Arrival is a fixture, but both interactions,
# the intermediate flag and the saved state must go through the live game.
func _pair_keepsake(zone: String, room: String, flag: String) -> void:
	await _load_hill(zone)
	var plan: Dictionary = _map.book.routes[room]
	for point in ["anchor", "seat"]:
		var at: Vector2 = plan.exposure[point]
		await _arrive(room, at.x)
		Input.action_press("brake")
		_rider.travel_rescue_passage(plan.origin + at + Vector2.UP * 28)
		await _frames(18)
		var target = _map.active.get_node("PrintTool" if point == "anchor" else "PrintFind")
		_expect(InteractionFocus.focused == target, room + " reach " + point)
		_press_interact()
		await _frames(9)
		_release()
		var flags: Dictionary = SaveSystem.read_slot(SaveSystem.active_slot).story_flags
		_expect(flags.get(flag, false) == (point == "seat") and flags.get(flag + "_set", false),
				room + " save " + point)
	await _leave_hill()
	SaveSystem.apply_progress(SaveSystem.read_slot(SaveSystem.active_slot), true)


func _foot() -> Vector2:
	return _map.active.to_local(_rider.global_position + BOOTS)


func _on(rail: PackedVector2Array) -> bool:
	var foot := _foot()
	return _rider.is_on_floor() and foot.x >= rail[0].x - 8 and foot.x <= rail[-1].x + 8 \
			and absf(foot.y - Land.foot(rail, foot.x).y) < 9


func _jump(rail: PackedVector2Array, way: int) -> void:
	var start := _foot()
	Input.action_press("brake")
	Input.action_press("jump")
	await _frames(1)
	Input.action_release("brake")
	Input.action_press("move_right" if way > 0 else "move_left")
	await _land()
	_expect(_on(rail), _room.id + " wrong landing from " + str(start) + " to " + str(_foot()))


func _coast(x: float, stop := false) -> void:
	var way := signf(x - _foot().x)
	Input.action_press("move_right" if way > 0 else "move_left")
	for i in 600:
		await get_tree().physics_frame
		if (_foot().x - x) * way >= 0:
			break
	_release()
	_expect((_foot().x - x) * way >= 0, _room.id + " reach " + str(x))
	if stop:
		Input.action_press("brake")
		await _frames(30)
		Input.action_release("brake")


func _swing(way: int, repeats := 1) -> void:
	_rider.face_passage_exit(way < 0)
	for i in repeats:
		Input.action_press("attack")
		await _frames(5)
		Input.action_release("attack")
		await _frames(35)


func _on_snow(rail: PackedVector2Array, x: float) -> void:
	_release()
	Input.action_press("brake")
	_rider.travel_rescue_passage(_room.origin + Land.foot(rail, x) + Vector2.UP * 28)
	await _frames(12)
	Input.action_release("brake")
	_expect(_on(rail), "start on the intended shelf at " + str(x))


func _land() -> void:
	for i in 130:
		await get_tree().physics_frame
		if _rider.is_on_floor():
			break
	_release()
	await _frames(2)
