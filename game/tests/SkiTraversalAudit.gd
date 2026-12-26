extends Node

var failures: Array[String] = []

func _ski(p: CharacterBody2D, x: float) -> void:
	for i in 1450:
		if not is_instance_valid(p):
			_expect(false, "skier lost on the way to " + str(x))
			break
		var dx := x-p.position.x
		var vx := p.velocity.x
		Input.action_release("move_left")
		Input.action_release("move_right")
		Input.action_release("brake")
		if absf(dx)<12 and absf(vx)<40 and p.is_on_floor():
			break
		if p.is_on_floor() and vx*dx>0 and absf(vx)>55 and vx*vx/1600 > absf(dx)-8:
			Input.action_press("brake")
		else:
			Input.action_press("move_right" if dx>0 else "move_left")
		await get_tree().physics_frame
	Input.action_release("move_right")
	Input.action_release("move_left")
	Input.action_press("brake")
	await _frames(15)
	Input.action_release("brake")

func _hop_toward(action: String, frames: int) -> void:
	Input.action_press(action)
	Input.action_press("jump")
	await _frames(frames)
	Input.action_release("jump")
	Input.action_release(action)

func _press_interact() -> void:
	var event := InputEventAction.new()
	event.action = "interact"
	event.pressed = true
	get_viewport().push_input(event)
	event = event.duplicate()
	event.pressed = false
	get_viewport().push_input(event)

func _watch_upgrade(expected := "") -> void:
	var clip = get_tree().get_first_node_in_group("gear_reveal")
	if not expected.is_empty():
		_expect(clip != null and clip.is_visible_in_tree() and get_tree().paused
			and clip.title == expected and not clip.gain.is_empty(), "missing upgrade: " + expected)
	if clip == null: return
	for tick in 246:
		if not is_instance_valid(clip) or not clip.is_inside_tree(): return
		await get_tree().physics_frame
	_expect(false, "upgrade did not yield control: " + expected)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _expect(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
