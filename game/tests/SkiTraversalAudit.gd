extends Node

var failures: Array[String] = []

func _ski(p: CharacterBody2D, x: float) -> void:
	for i in 1450:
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

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _expect(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
